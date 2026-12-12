local __kekOk, __kekErr = pcall(function()

--==================================================
-- KEK SKELETON VISUALIZER  v4.8
-- By ToxicWar [AI code]
-- UI v4: adaptive layout (phone / tablet / PC), live preview,
--        player list, accent themes, mini HUD
--==================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Stats = game:GetService("Stats")

local me = Players.LocalPlayer
local playerGui = me:WaitForChild("PlayerGui")

-- Язык интерфейса: по умолчанию как в клиенте Roblox (ru -> русский, иначе английский)
local lang = "en"
pcall(function()
    if string.sub(string.lower(tostring(me.LocaleId)), 1, 2) == "ru" then
        lang = "ru"
    end
end)

-- Если скрипт запущен повторно — аккуратно гасим прошлую копию (соединения, отрисовку)
local kekEnv = (getgenv and getgenv()) or _G
if type(kekEnv.__KekCleanup) == "function" then
    pcall(kekEnv.__KekCleanup)
end

local oldGui = playerGui:FindFirstChild("KekGUI")
if oldGui then oldGui:Destroy() end

local VERSION = "v4.8"

local alive = true
local enabled = false
local showNames = true
local showHeads = true
local showLines = true
local maxDistance = math.huge -- math.huge = без ограничения
local maxDistValue = 2000      -- значение ползунка (2000 = без ограничения)

-- Дополнительные элементы ESP
local showHealth = false
local showDistance = false
local showTracers = false
local tracerOrigin = "bottom" -- "bottom" | "center" | "top"
local lineThickness = 2

-- Радужный режим
local rainbowEnabled = false
local rainbowSpeed = 4        -- 1..10
local currentRainbow = Color3.fromRGB(255, 0, 0)

local autoSave = true
local userScale = 1

-- Цели ESP и радар
local espFilter = "all"       -- "all" | "enemies" | "allies"
local radarEnabled = false
local radarRange = 200
local radarSize = 130
local espInfo = {tracked = 0, bots = 0}

-- Настройки ESP для ботов / NPC (вкладка Bots)
local bot = {
    enabled = false,
    color = nil,                 -- nil = стандартный оранжевый
    rainbow = false,
    names = true, heads = true, lines = true,
    health = false, distance = false, tracers = false,
    radar = true,
    maxDistValue = 2000, maxDist = math.huge,
    limit = 500,              -- максимум ботов с ESP (настраивается 10–500)
    include = "", exclude = "",
    includeList = {}, excludeList = {}, fver = 0,
}


-- Color overrides
local colorMode = nil -- nil = auto, "all", "enemies", "teammates"
local allColor = nil
local enemyColor = nil
local teammateColor = nil

-- ESP path preference (сохраняется, как и раньше)
local espPath = "auto" -- auto, standard, custom, nameonly

-- Ручные настройки по игрокам (вкладка Players)
local manualAllies = {}   -- [Player] = true -> считать тиммейтом
local ignoredPlayers = {} -- [Player] = true -> не рисовать

-- Как открывается меню (вкладка Launcher)
local launcherMode = "ball"   -- "ball" | "bar" | "key"
local ballShape = "circle"    -- "circle" | "rounded" | "square"
local ballSize = 56
local twMark = false          -- фирменный знак "TW" в центре кнопки
local keyCombo = {Enum.KeyCode.RightShift}

local drawings = {}
local connections = {}
local colorCache = {}
local skeletonCache = setmetatable({}, {__mode = "k"})
local headSizeCache = setmetatable({}, {__mode = "k"})
local playersCache = {}
local playersCacheTime = 0

local DEFAULT_COLOR = Color3.fromRGB(170, 115, 255)

-- Задаются ниже / в блоке логики
local onSkeletonToggled
local playerColorProvider
local setEnabledFromUI
local refreshPlayers
local refreshPreview
local refreshTabs
local setMenuOpen, toggleMenu, refreshLauncher
local saveSettingsNow
local resetAllSettings

--==================================================
-- THEME + HELPERS
--==================================================

local THEME = {
    bg        = Color3.fromRGB(13, 13, 20),
    surface   = Color3.fromRGB(20, 20, 30),
    card      = Color3.fromRGB(27, 27, 40),
    cardHover = Color3.fromRGB(35, 35, 52),
    stroke    = Color3.fromRGB(46, 45, 68),
    off       = Color3.fromRGB(58, 57, 80),
    accent    = Color3.fromRGB(140, 95, 255),
    accent2   = Color3.fromRGB(96, 165, 250),
    accentDim = Color3.fromRGB(58, 45, 110),
    text      = Color3.fromRGB(242, 242, 252),
    sub       = Color3.fromRGB(150, 150, 174),
    good      = Color3.fromRGB(95, 225, 125),
    warn      = Color3.fromRGB(255, 205, 75),
    bad       = Color3.fromRGB(255, 85, 85),
}

local ACCENTS = {
    {name = "Violet",   a = Color3.fromRGB(140, 95, 255),  b = Color3.fromRGB(96, 165, 250)},
    {name = "Ocean",    a = Color3.fromRGB(56, 189, 248),  b = Color3.fromRGB(99, 102, 241)},
    {name = "Emerald",  a = Color3.fromRGB(52, 211, 153),  b = Color3.fromRGB(56, 189, 248)},
    {name = "Crimson",  a = Color3.fromRGB(248, 80, 100),  b = Color3.fromRGB(251, 146, 60)},
    {name = "Sunset",   a = Color3.fromRGB(251, 146, 60),  b = Color3.fromRGB(244, 114, 182)},
    {name = "Rose",     a = Color3.fromRGB(236, 72, 153),  b = Color3.fromRGB(168, 85, 247)},
    {name = "Gold",     a = Color3.fromRGB(214, 158, 28),  b = Color3.fromRGB(240, 112, 60)},
    {name = "Lime",     a = Color3.fromRGB(98, 170, 24),   b = Color3.fromRGB(34, 197, 94)},
    {name = "Cyan",     a = Color3.fromRGB(8, 170, 205),   b = Color3.fromRGB(16, 130, 230)},
    {name = "Indigo",   a = Color3.fromRGB(99, 102, 241),  b = Color3.fromRGB(139, 92, 246)},
    {name = "Blood",    a = Color3.fromRGB(190, 24, 60),   b = Color3.fromRGB(120, 20, 40)},
    {name = "Graphite", a = Color3.fromRGB(112, 112, 122), b = Color3.fromRGB(172, 172, 186)},
}
local accentIndex = 1

THEME.accentDim = THEME.accent:Lerp(THEME.bg, 0.62)

-- Всё, что зависит от акцентного цвета, регистрируется здесь и перекрашивается разом
local accentBindings = {}
local function onAccent(fn)
    fn()
    accentBindings[#accentBindings + 1] = fn
end

local function applyAccent(index)
    local p = ACCENTS[index]
    if not p then return end
    accentIndex = index
    THEME.accent = p.a
    THEME.accent2 = p.b
    THEME.accentDim = p.a:Lerp(THEME.bg, 0.62)
    for i = 1, #accentBindings do
        pcall(accentBindings[i])
    end
end

-- Радуга: цвет считается один раз за кадр и квантуется (меньше записей свойств)
local function updateRainbow(now)
    local hue = (now * rainbowSpeed * 0.04) % 1
    hue = math.floor(hue * 90) / 90
    currentRainbow = Color3.fromHSV(hue, 0.85, 1)
end

--==================================================
-- I18N: English / Русский (переключается в Settings → Language)
--==================================================
-- Все видимые тексты проходят через эту систему. Английская фраза — ключ,
-- русская — перевод (словарь двунаправленный: известная фраза любого языка
-- приводится к выбранному языку).
local L = {items = {}, watchers = {}, byAny = {}, root = nil}

do
    local DICT = {
        {"Home", "Главная"},
        {"Colors", "Цвета"},
        {"Players", "Игроки"},
        {"Bots", "Боты"},
        {"Launcher", "Запуск"},
        {"Settings", "Настройки"},
        {"RShift — hide menu", "RShift — скрыть меню"},
        {"Tap to enable", "Нажмите, чтобы включить"},
        {"Active — tap to disable", "Активно — нажмите, чтобы выключить"},
        {"ESP ON", "ESP ВКЛ"},
        {"ESP OFF", "ESP ВЫКЛ"},
        {"ON", "ВКЛ"},
        {"OFF", "ВЫКЛ"},
        {"Names", "Ники"},
        {"Heads", "Головы"},
        {"Lines", "Линии"},
        {"Health", "Здоровье"},
        {"Distance", "Дистанция"},
        {"Tracers", "Трейсеры"},
        {"Tracked", "Отслежено"},
        {"Range", "Дальность"},
        {"Performance", "Производительность"},
        {"Ping, ms", "Пинг, мс"},
        {"Radar", "Радар"},
        {"Mini-map of players around you", "Мини-карта игроков вокруг вас"},
        {"Radar range", "Дальность радара"},
        {"Radar size", "Размер радара"},
        {"Live preview", "Предпросмотр"},
        {"Player", "Игрок"},
        {"Display", "Отображение"},
        {"Health bar", "Полоска здоровья"},
        {"Health bar above the name", "Полоска здоровья над ником"},
        {"Distance next to the name", "Дистанция рядом с ником"},
        {"Lines from the screen to players", "Линии от экрана к игрокам"},
        {"Tracers start from", "Трейсеры начинаются из"},
        {"Bottom", "Низ"},
        {"Center", "Центр"},
        {"Top", "Верх"},
        {"Line thickness", "Толщина линий"},
        {"Who to show", "Кого показывать"},
        {"Everyone", "Все игроки"},
        {"Enemies", "Враги"},
        {"Allies", "Союзники"},
        {"Teams come from the game; mark allies manually on the Players tab.", "Команды берутся из игры; союзников можно отметить вручную на вкладке «Игроки»."},
        {"Limits", "Ограничения"},
        {"Max distance", "Макс. дистанция"},
        {"All", "Все"},
        {"Teammates", "Тиммейты"},
        {"No matching players (%s)", "Нет подходящих игроков (%s)"},
        {"Color set: %s", "Цвет задан: %s"},
        {"Applies to the selected group. Auto uses team colors or name-tag colors.", "Применяется к выбранной группе. Авто — цвета команд или ников."},
        {"Palette", "Палитра"},
        {"Reset colors (Auto)", "Сбросить цвета (Авто)"},
        {"Colors reset to Auto", "Цвета сброшены в Авто"},
        {"Rainbow", "Радуга"},
        {"Rainbow ESP", "Радужный ESP"},
        {"Smooth rainbow cycle (overrides chosen colors)", "Плавный перелив радуги (перекрывает выбранные цвета)"},
        {"Rainbow ESP enabled", "Радужный ESP включён"},
        {"Rainbow ESP disabled", "Радужный ESP выключен"},
        {"Rainbow speed", "Скорость радуги"},
        {"Custom color: #RRGGBB + Enter", "Свой цвет: #RRGGBB + Enter"},
        {"Invalid HEX, example: #8C5FFF", "Неверный HEX, пример: #8C5FFF"},
        {"Search player...", "Поиск игрока..."},
        {"No other players on the server", "Других игроков на сервере нет"},
        {"Nothing found", "Ничего не найдено"},
        {"Name", "Имя"},
        {"Hidden", "Скрытые"},
        {"Hide all", "Скрыть всех"},
        {"Show all", "Показать всех"},
        {"Clear allies", "Сбросить союзников"},
        {"All players hidden", "Все игроки скрыты"},
        {"All players visible again", "Все игроки снова видны"},
        {"Allies cleared", "Союзники сброшены"},
        {"Ally", "Союзник"},
        {"Hide", "Скрыть"},
        {"%s is now an ally", "%s теперь союзник"},
        {"%s removed from allies", "%s убран из союзников"},
        {"%s hidden", "%s скрыт"},
        {"%s visible again", "%s снова виден"},
        {"Bots / NPC", "Боты / NPC"},
        {"Bot ESP", "ESP ботов"},
        {"Track characters with a Humanoid that are not players", "Отслеживает персонажей с Humanoid, которые не игроки"},
        {"Bot ESP enabled", "ESP ботов включён"},
        {"Bot ESP disabled", "ESP ботов выключен"},
        {"Bots found", "Найдено ботов"},
        {"Color", "Цвет"},
        {"Smooth rainbow cycle for bots", "Плавный перелив радуги для ботов"},
        {"Default color (orange)", "Цвет по умолчанию (оранжевый)"},
        {"Bot color reset to default", "Цвет ботов сброшен"},
        {"Show on radar", "Показывать на радаре"},
        {"Bots appear on the Home radar", "Боты отображаются на радаре на главной"},
        {"Max bots drawn", "Макс. число ботов"},
        {"Filters", "Фильтры"},
        {"Only names containing", "Только имена, содержащие"},
        {"e.g. zombie, boss", "напр. zombie, boss"},
        {"Ignore names containing", "Игнорировать имена, содержащие"},
        {"e.g. dummy, shop", "напр. dummy, shop"},
        {"Separate words with commas. Leave empty to show every bot.", "Слова через запятую. Пусто — показывать всех ботов."},
        {"Ball", "Шарик"},
        {"Bar", "Полоска"},
        {"Key", "Клавиша"},
        {"Floating button: tap it to open the menu. Drag it anywhere.", "Плавающая кнопка: нажмите, чтобы открыть меню. Её можно перетащить куда угодно."},
        {"White bar at the bottom of the screen: tap it or swipe up to open the menu.", "Белая полоска внизу экрана: нажмите или потяните вверх, чтобы открыть меню."},
        {"Open the menu with a key or a key combination (keyboard required).", "Открытие меню клавишей или сочетанием клавиш (нужна клавиатура)."},
        {"Circle", "Круг"},
        {"Rounded", "Скруглённый"},
        {"Square", "Квадрат"},
        {"Button size", "Размер кнопки"},
        {"TW mark", "Знак TW"},
        {"ToxicWar mark in the center of the button", "Знак ToxicWar в центре кнопки"},
        {"TW mark enabled — by ToxicWar", "Знак TW включён — by ToxicWar"},
        {"TW mark disabled", "Знак TW выключен"},
        {"This is how the bar looks at the bottom of the screen", "Так выглядит полоска внизу экрана"},
        {"Hotkey", "Горячая клавиша"},
        {"Tap the button, then press keys", "Нажмите кнопку, затем нужные клавиши"},
        {"Combination: hold 2–3 keys at once (for example Ctrl + M), then release. Esc cancels.", "Сочетание: зажмите 2–3 клавиши одновременно (например Ctrl + M), затем отпустите. Esc — отмена."},
        {"Press keys…", "Нажмите клавиши…"},
        {"Press a key or a combination", "Нажмите клавишу или сочетание"},
        {"Cancelled", "Отмена"},
        {"Hotkey: %s", "Горячая клавиша: %s"},
        {"Mode: %s — minimize the menu with “–”", "Режим: %s — сверните меню кнопкой «–»"},
        {"This mode needs a keyboard", "Для этого режима нужна клавиатура"},
        {"Theme", "Тема"},
        {"Theme: %s", "Тема: %s"},
        {"Language", "Язык"},
        {"Interface", "Интерфейс"},
        {"UI size", "Размер интерфейса"},
        {"Detection path", "Метод поиска"},
        {"Auto (Recommended)", "Авто (рекомендуется)"},
        {"Tries every method", "Пробует все методы"},
        {"Standard Rigs", "Стандартные риги"},
        {"R15 / R6 only", "Только R15 / R6"},
        {"Custom Parts", "Свои части"},
        {"Searches all descendants", "Поиск по всем потомкам"},
        {"Name Tags Only", "Только ники"},
        {"Colors from name tags only", "Цвет только по никам"},
        {"Path: %s", "Метод: %s"},
        {"Storage", "Сохранение"},
        {"Auto-save", "Автосохранение"},
        {"Save settings between launches", "Сохранять настройки между запусками"},
        {"Not available in this executor", "Недоступно в этом экзекуторе"},
        {"Auto-save enabled", "Автосохранение включено"},
        {"Auto-save disabled", "Автосохранение выключено"},
        {"This executor cannot save files", "Экзекутор не поддерживает сохранение файлов"},
        {"Reset all settings", "Сбросить все настройки"},
        {"Tap again to confirm", "Нажмите ещё раз для подтверждения"},
        {"All settings were reset to defaults", "Все настройки сброшены к значениям по умолчанию"},
        {"About", "О программе"},
        {"Link copied: %s", "Ссылка скопирована: %s"},
        {"Skeleton ESP enabled", "Skeleton ESP включён"},
        {"Skeleton ESP disabled", "Skeleton ESP выключен"},
        {"Violet", "Фиолетовый"},
        {"Ocean", "Океан"},
        {"Emerald", "Изумруд"},
        {"Crimson", "Багровый"},
        {"Sunset", "Закат"},
        {"Rose", "Роза"},
        {"Gold", "Золото"},
        {"Lime", "Лайм"},
        {"Cyan", "Циан"},
        {"Indigo", "Индиго"},
        {"Blood", "Кровь"},
        {"Graphite", "Графит"},
        {"%d studs", "%d стад."},
        {"m", "м"},
        {"Ping: %d ms", "Пинг: %d мс"},
        {"Ping: N/A", "Пинг: н/д"},
        {"Ping: ...", "Пинг: ..."},
        {"N/A", "н/д"},
        {"Skeleton Visualizer", "Визуализатор скелетов"},
        {"by ToxicWar", "от ToxicWar"},
        {"Show radar", "Показать радар"},
        {"%d px", "%d пикс."},
    }

    for _, pair in ipairs(DICT) do
        local entry = {en = pair[1], ru = pair[2]}
        L.byAny[pair[1]] = entry
        L.byAny[pair[2]] = entry
    end
end

-- Перевод строки на текущий язык (неизвестные строки возвращаются как есть)
local function tx(s)
    local e = L.byAny[s]
    if e then
        return e[lang]
    end
    return s
end

-- Перевод шаблона + подстановка значений: tf("Theme: %s", name)
local function tf(fmt, ...)
    return string.format(tx(fmt), ...)
end

-- Запоминает исходную строку и ставит перевод
function L.reg(inst, prop, orig)
    local rec = L.items[inst]
    if not rec then
        rec = {}
        L.items[inst] = rec
    end
    rec[prop] = orig
    inst[prop] = tx(orig)
end

-- Меняет текст элемента с учётом языка (и запоминает его для смены языка)
local function setText(inst, str)
    L.reg(inst, "Text", str)
end

-- Подписка на смену языка (для текстов, которые собираются кодом)
function L.watch(fn)
    L.watchers[#L.watchers + 1] = fn
end

-- Применить язык: 1) элементы из реестра, 2) страховочный обход всего GUI, 3) динамические тексты
function L.refresh()
    -- работаем с копией списка: при смене Text могут срабатывать чужие обработчики
    local list = {}
    for inst, rec in pairs(L.items) do
        if inst.Parent then
            list[#list + 1] = {inst, rec}
        else
            L.items[inst] = nil
        end
    end

    for i = 1, #list do
        local inst, rec = list[i][1], list[i][2]
        for prop, orig in pairs(rec) do
            pcall(function()
                inst[prop] = tx(orig)
            end)
        end
    end

    -- Страховка: любой текст в интерфейсе, который является известной фразой, приводится к выбранному языку
    -- (ловит элементы, которые по какой-то причине не попали в реестр)
    if L.root then
        for _, d in ipairs(L.root:GetDescendants()) do
            if (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) and not d:GetAttribute("NoI18n") then
                pcall(function()
                    local e = L.byAny[d.Text]
                    if e and d.Text ~= e[lang] then
                        d.Text = e[lang]
                    end
                    if d:IsA("TextBox") then
                        local pe = L.byAny[d.PlaceholderText]
                        if pe and d.PlaceholderText ~= pe[lang] then
                            d.PlaceholderText = pe[lang]
                        end
                    end
                end)
            end
        end
    end

    for i = 1, #L.watchers do
        pcall(L.watchers[i])
    end
end

--==================================================
-- SYNC: единый реестр «обновить виджет из состояния» (нужен для сброса и синхронизации вкладок)
--==================================================
local Sync = {byKey = {}, all = {}}

function Sync.add(key, fn)
    if key then
        local list = Sync.byKey[key]
        if not list then
            list = {}
            Sync.byKey[key] = list
        end
        list[#list + 1] = fn
    else
        Sync.all[#Sync.all + 1] = fn
    end
end

-- Sync.run("key") — обновить виджеты одной настройки; Sync.run() — обновить вообще всё
function Sync.run(key)
    local function go(list)
        for i = 1, #list do
            pcall(list[i])
        end
    end
    if key then
        if Sync.byKey[key] then go(Sync.byKey[key]) end
    else
        for _, list in pairs(Sync.byKey) do
            go(list)
        end
    end
    go(Sync.all)
end

--==================================================
-- SETTINGS SAVE / LOAD / RESET (если экзекутор поддерживает writefile / readfile)
--==================================================
do
    local HttpService = game:GetService("HttpService")
    local SETTINGS_FILE = "KekESP_settings.json"
    local lastSavedJson
    local defaultsData

    local function pickColor(v)
        if type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" and type(v[3]) == "number" then
            return Color3.fromRGB(math.clamp(v[1], 0, 255), math.clamp(v[2], 0, 255), math.clamp(v[3], 0, 255))
        end
        return nil
    end

    local function packColor(c)
        if not c then return nil end
        return {math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)}
    end

    local function getFlag(t, key, current)
        if type(t[key]) == "boolean" then return t[key] end
        return current
    end
    local function getNum(t, key, current, lo, hi)
        local v = t[key]
        if type(v) == "number" then return math.clamp(v, lo, hi) end
        return current
    end
    local function getPick(t, key, current, allowed)
        local v = t[key]
        if type(v) == "string" and allowed[v] then return v end
        return current
    end

    -- Детерминированная строка для сравнения (порядок ключей в JSON не гарантирован)
    local function stable(v)
        if type(v) == "table" then
            local keys = {}
            for k in pairs(v) do
                keys[#keys + 1] = tostring(k)
            end
            table.sort(keys)
            local parts = {}
            for _, k in ipairs(keys) do
                local val = v[k]
                if val == nil then val = v[tonumber(k)] end
                parts[#parts + 1] = k .. "=" .. stable(val)
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
        return tostring(v)
    end

    local function parseList(str)
        local list = {}
        for token in string.gmatch(str or "", "[^,]+") do
            token = string.lower((string.gsub(token, "^%s*(.-)%s*$", "%1")))
            if token ~= "" then
                list[#list + 1] = token
            end
        end
        return list
    end

    local function collectSettings()
        local combo = {}
        for i, kc in ipairs(keyCombo) do
            combo[i] = kc.Name
        end
        return {
            lang = lang,
            showNames = showNames, showHeads = showHeads, showLines = showLines,
            showHealth = showHealth, showDistance = showDistance, showTracers = showTracers,
            tracerOrigin = tracerOrigin, lineThickness = lineThickness,
            maxDistValue = maxDistValue,
            rainbowEnabled = rainbowEnabled, rainbowSpeed = rainbowSpeed,
            colorMode = colorMode,
            allColor = packColor(allColor), enemyColor = packColor(enemyColor), teammateColor = packColor(teammateColor),
            espPath = espPath,
            launcherMode = launcherMode, ballShape = ballShape, ballSize = ballSize, twMark = twMark,
            keyCombo = combo,
            accentIndex = accentIndex, userScale = userScale, autoSave = autoSave,
            espFilter = espFilter, radarEnabled = radarEnabled,
            radarRange = radarRange, radarSize = radarSize,
            bot = {
                enabled = bot.enabled, color = packColor(bot.color), rainbow = bot.rainbow,
                names = bot.names, heads = bot.heads, lines = bot.lines,
                health = bot.health, distance = bot.distance, tracers = bot.tracers, radar = bot.radar,
                maxDistValue = bot.maxDistValue, limit = bot.limit,
                include = bot.include, exclude = bot.exclude,
            },
        }
    end

    -- Применяет таблицу настроек к состоянию (с проверкой значений)
    local function applyData(data)
        lang = getPick(data, "lang", lang, {en = true, ru = true})

        showNames = getFlag(data, "showNames", showNames)
        showHeads = getFlag(data, "showHeads", showHeads)
        showLines = getFlag(data, "showLines", showLines)
        showHealth = getFlag(data, "showHealth", showHealth)
        showDistance = getFlag(data, "showDistance", showDistance)
        showTracers = getFlag(data, "showTracers", showTracers)
        tracerOrigin = getPick(data, "tracerOrigin", tracerOrigin, {bottom = true, center = true, top = true})
        lineThickness = math.floor(getNum(data, "lineThickness", lineThickness, 1, 5))

        maxDistValue = math.floor(getNum(data, "maxDistValue", maxDistValue, 100, 2000) / 50 + 0.5) * 50
        maxDistance = (maxDistValue >= 2000) and math.huge or maxDistValue

        rainbowEnabled = getFlag(data, "rainbowEnabled", rainbowEnabled)
        rainbowSpeed = math.floor(getNum(data, "rainbowSpeed", rainbowSpeed, 1, 10))

        local modes = {all = true, enemies = true, teammates = true}
        colorMode = (type(data.colorMode) == "string" and modes[data.colorMode]) and data.colorMode or nil
        allColor = pickColor(data.allColor)
        enemyColor = pickColor(data.enemyColor)
        teammateColor = pickColor(data.teammateColor)
        espPath = getPick(data, "espPath", espPath, {auto = true, standard = true, custom = true, nameonly = true})

        launcherMode = getPick(data, "launcherMode", launcherMode, {ball = true, bar = true, key = true})
        ballShape = getPick(data, "ballShape", ballShape, {circle = true, rounded = true, square = true})
        ballSize = math.floor(getNum(data, "ballSize", ballSize, 40, 90) / 2 + 0.5) * 2
        twMark = getFlag(data, "twMark", twMark)

        if type(data.keyCombo) == "table" then
            local list = {}
            for _, name in ipairs(data.keyCombo) do
                if type(name) == "string" and #list < 3 then
                    local okKey, kc = pcall(function() return Enum.KeyCode[name] end)
                    if okKey and kc then list[#list + 1] = kc end
                end
            end
            if #list > 0 then keyCombo = list end
        end

        local ai = data.accentIndex
        if type(ai) == "number" and ACCENTS[math.floor(ai)] then
            accentIndex = math.floor(ai)
            THEME.accent = ACCENTS[accentIndex].a
            THEME.accent2 = ACCENTS[accentIndex].b
            THEME.accentDim = THEME.accent:Lerp(THEME.bg, 0.62)
        end

        userScale = math.floor(getNum(data, "userScale", userScale, 0.7, 1.3) * 20 + 0.5) / 20
        autoSave = getFlag(data, "autoSave", autoSave)

        espFilter = getPick(data, "espFilter", espFilter, {all = true, enemies = true, allies = true})
        radarEnabled = getFlag(data, "radarEnabled", radarEnabled)
        radarRange = math.floor(getNum(data, "radarRange", radarRange, 50, 500) / 25 + 0.5) * 25
        radarSize = math.floor(getNum(data, "radarSize", radarSize, 90, 220) / 10 + 0.5) * 10

        local b = data.bot
        if type(b) == "table" then
            bot.enabled = getFlag(b, "enabled", bot.enabled)
            bot.color = pickColor(b.color)
            bot.rainbow = getFlag(b, "rainbow", bot.rainbow)
            bot.names = getFlag(b, "names", bot.names)
            bot.heads = getFlag(b, "heads", bot.heads)
            bot.lines = getFlag(b, "lines", bot.lines)
            bot.health = getFlag(b, "health", bot.health)
            bot.distance = getFlag(b, "distance", bot.distance)
            bot.tracers = getFlag(b, "tracers", bot.tracers)
            bot.radar = getFlag(b, "radar", bot.radar)
            bot.maxDistValue = math.floor(getNum(b, "maxDistValue", bot.maxDistValue, 100, 2000) / 50 + 0.5) * 50
            bot.maxDist = (bot.maxDistValue >= 2000) and math.huge or bot.maxDistValue
            bot.limit = math.floor(getNum(b, "limit", bot.limit, 10, 500) / 10 + 0.5) * 10
            bot.include = type(b.include) == "string" and string.sub(b.include, 1, 120) or ""
            bot.exclude = type(b.exclude) == "string" and string.sub(b.exclude, 1, 120) or ""
            bot.includeList = parseList(bot.include)
            bot.excludeList = parseList(bot.exclude)
            bot.fver += 1
        end
    end

    local function loadSettings()
        if not (readfile and isfile) then return end

        local ok, data = pcall(function()
            if not isfile(SETTINGS_FILE) then return nil end
            return HttpService:JSONDecode(readfile(SETTINGS_FILE))
        end)
        if not ok or type(data) ~= "table" then return end

        local okApply = pcall(applyData, data)
        if not okApply then
            -- повреждённый файл не должен ломать запуск: возвращаемся к настройкам по умолчанию
            pcall(applyData, defaultsData)
        end
        autoSave = getFlag(data, "autoSave", autoSave)
    end

    -- force = true: записать один раз даже при выключенном автосохранении
    saveSettingsNow = function(force)
        if not writefile then return end
        if not autoSave and not force then return end
        local data = collectSettings()
        local key = stable(data)
        if key ~= lastSavedJson then
            local ok, json = pcall(function()
                return HttpService:JSONEncode(data)
            end)
            if ok then
                lastSavedJson = key
                pcall(writefile, SETTINGS_FILE, json)
            end
        end
    end

    -- Реальный сброс: все настройки возвращаются к значениям «как при первом запуске»
    resetAllSettings = function()
        pcall(applyData, defaultsData)

        for k in pairs(manualAllies) do manualAllies[k] = nil end
        for k in pairs(ignoredPlayers) do ignoredPlayers[k] = nil end
        espFilter = "all"

        Sync.run() -- обновляет все переключатели, ползунки, темы, язык и т.д.
    end

    kekEnv.__KekDeleteSettings = function()
        local removed = false
        pcall(function()
            if delfile and isfile and isfile(SETTINGS_FILE) then
                delfile(SETTINGS_FILE)
                removed = true
            end
        end)
        lastSavedJson = nil
        return removed
    end

    defaultsData = collectSettings() -- снимок настроек по умолчанию (до загрузки файла)
    loadSettings()
end

local function tween(obj, props, duration, style, direction)
    local tw = TweenService:Create(
        obj,
        TweenInfo.new(
            duration or 0.15,
            style or Enum.EasingStyle.Quad,
            direction or Enum.EasingDirection.Out
        ),
        props
    )
    tw:Play()
    return tw
end

-- (имя round используется и в логике ниже)
local function round(object, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = object
    return c
end

local function new(class, props)
    local inst = Instance.new(class)
    for k, v in pairs(props) do
        if k ~= "Parent" then
            inst[k] = v
        end
    end

    -- локализация: известные строки переводятся и запоминаются для смены языка
    local t = props.Text
    if type(t) == "string" and L.byAny[t] then
        L.reg(inst, "Text", t)
    end
    local pt = props.PlaceholderText
    if type(pt) == "string" and L.byAny[pt] then
        L.reg(inst, "PlaceholderText", pt)
    end

    inst.Parent = props.Parent
    return inst
end

local function addStroke(obj, color, thickness, transparency)
    return new("UIStroke", {
        Color = color or THEME.stroke,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = obj,
    })
end

local function padding(obj, l, t, r, b)
    return new("UIPadding", {
        PaddingLeft = UDim.new(0, l or 0),
        PaddingTop = UDim.new(0, t or 0),
        PaddingRight = UDim.new(0, r or 0),
        PaddingBottom = UDim.new(0, b or 0),
        Parent = obj,
    })
end

local function label(parent, text, size, color, font, xAlign)
    return new("TextLabel", {
        BackgroundTransparency = 1,
        Text = text,
        TextSize = size or 13,
        TextColor3 = color or THEME.text,
        Font = font or Enum.Font.Gotham,
        TextXAlignment = xAlign or Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Parent = parent,
    })
end

local function accentGradient(obj, rotation)
    local g = new("UIGradient", {Rotation = rotation or 0, Parent = obj})
    onAccent(function()
        g.Color = ColorSequence.new(THEME.accent, THEME.accent2)
    end)
    return g
end

local function hover(btn, base, over)
    btn.AutoButtonColor = false
    btn.MouseEnter:Connect(function()
        tween(btn, {BackgroundColor3 = over}, 0.12)
    end)
    btn.MouseLeave:Connect(function()
        tween(btn, {BackgroundColor3 = base}, 0.12)
    end)
end

-- Тактильный отклик: кнопка слегка «вдавливается» при нажатии и пружинит обратно
local function pressable(btn, depth)
    local sc = new("UIScale", {Scale = 1, Parent = btn})
    btn.MouseButton1Down:Connect(function()
        tween(sc, {Scale = depth or 0.96}, 0.08)
    end)
    local function release()
        tween(sc, {Scale = 1}, 0.28, Enum.EasingStyle.Back)
    end
    btn.MouseButton1Up:Connect(release)
    btn.MouseLeave:Connect(release)
    return sc
end

local function isTeammateOf(p)
    if manualAllies[p] then
        return true
    end

    local myTeam = me.Team
    local myTeamColor = (not me.Neutral) and me.TeamColor and me.TeamColor.Color

    if myTeam and p.Team and p.Team == myTeam then
        return true
    end

    if myTeamColor and not p.Neutral and p.TeamColor and p.TeamColor.Color == myTeamColor then
        return true
    end

    local myAttr = me:GetAttribute("Team") or me:GetAttribute("TeamName") or me:GetAttribute("Faction")
    local pAttr = p:GetAttribute("Team") or p:GetAttribute("TeamName") or p:GetAttribute("Faction")
    if myAttr and pAttr and myAttr == pAttr then
        return true
    end

    return false
end

--==================================================
-- ROOT GUI + WINDOW
--==================================================

local gui = new("ScreenGui", {
    Name = "KekGUI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 20,
    Parent = playerGui,
})

L.root = gui

-- Всё меню лежит в uiRoot, чтобы его можно было поднять поверх линий ESP
local uiRoot = new("Frame", {
    Name = "UIRoot",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Active = false,
    Parent = gui,
})

local LAND = {W = 700, H = 462}
local PORT = {W = 410, H = 690}
local currentBase = LAND

local menu = new("Frame", {
    Name = "MainMenu",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(LAND.W, LAND.H),
    BackgroundColor3 = THEME.bg,
    BorderSizePixel = 0,
    Parent = uiRoot,
})
round(menu, 20)
local uiScale = new("UIScale", {Scale = 1, Parent = menu})

-- Общий затемняющий слой: плавное открытие/закрытие меню и смена темы
local veil = new("Frame", {
    Name = "Veil",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.new(0, 0, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 90,
    Parent = menu,
})
round(veil, 20)

-- Лёгкий градиент фона
new("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(20, 19, 31), Color3.fromRGB(11, 11, 17)),
    Rotation = 90,
    Parent = menu,
})

-- Светящаяся рамка (градиент акцентного цвета)
local menuStroke = addStroke(menu, THEME.accent, 2, 0.1)
local menuStrokeGradient = new("UIGradient", {Rotation = 35, Parent = menuStroke})
onAccent(function()
    menuStrokeGradient.Color = ColorSequence.new(THEME.accent, THEME.accent2)
end)

--==================================================
-- HEADER
--==================================================

local header = new("Frame", {
    Name = "Header",
    Size = UDim2.new(1, 0, 0, 52),
    BackgroundTransparency = 1,
    Parent = menu,
})

do -- header branding
local logo = new("Frame", {
    Name = "Logo",
    Size = UDim2.fromOffset(34, 34),
    Position = UDim2.fromOffset(14, 9),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    Parent = header,
})
round(logo, 10)
accentGradient(logo, 45, true)
local logoText = label(logo, "K", 18, Color3.new(1, 1, 1), Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
logoText.Size = UDim2.fromScale(1, 1)

local titleLabel = label(header, "KEK", 17, THEME.text, Enum.Font.GothamBlack)
titleLabel.Name = "Title"
titleLabel.Size = UDim2.new(1, -250, 0, 20)
titleLabel.Position = UDim2.fromOffset(58, 7)

local subtitleLabel = label(header, "", 10, THEME.sub)
subtitleLabel.Size = UDim2.new(1, -250, 0, 14)
subtitleLabel.Position = UDim2.fromOffset(58, 27)
local function setSubtitle()
    subtitleLabel.Text = tx("Skeleton Visualizer") .. "  ·  " .. VERSION
end
setSubtitle()
L.watch(setSubtitle)

end -- header branding

local function headerButton(name, text, xOffset)
    local b = new("TextButton", {
        Name = name,
        Text = text,
        Size = UDim2.fromOffset(34, 34),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, xOffset, 0.5, 0),
        BackgroundColor3 = THEME.card,
        TextColor3 = THEME.sub,
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Parent = header,
    })
    round(b, 10)
    pressable(b, 0.88)
    return b
end

local close = headerButton("Close", "×", -12)
close.TextSize = 22
local minimize = headerButton("Minimize", "–", -52)

minimize.MouseEnter:Connect(function()
    tween(minimize, {BackgroundColor3 = THEME.cardHover, TextColor3 = THEME.text}, 0.12)
end)
minimize.MouseLeave:Connect(function()
    tween(minimize, {BackgroundColor3 = THEME.card, TextColor3 = THEME.sub}, 0.12)
end)
close.MouseEnter:Connect(function()
    tween(close, {BackgroundColor3 = THEME.bad, TextColor3 = Color3.new(1, 1, 1)}, 0.12)
end)
close.MouseLeave:Connect(function()
    tween(close, {BackgroundColor3 = THEME.card, TextColor3 = THEME.sub}, 0.12)
end)

-- Пилюля статуса (нажатие = быстрое включение/выключение ESP)
local statusPill = new("TextButton", {
    Name = "StatusPill",
    Text = "",
    Size = UDim2.fromOffset(96, 30),
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -92, 0.5, 0),
    BackgroundColor3 = THEME.card,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Parent = header,
})
round(statusPill, 15)
local pillStroke = addStroke(statusPill, THEME.stroke, 1, 0.3)
hover(statusPill, THEME.card, THEME.cardHover)

local pillDot = new("Frame", {
    Size = UDim2.fromOffset(9, 9),
    Position = UDim2.fromOffset(12, 10),
    BackgroundColor3 = THEME.off,
    BorderSizePixel = 0,
    Parent = statusPill,
})
round(pillDot, 5)

local pillText = label(statusPill, "ESP OFF", 11, THEME.text, Enum.Font.GothamBold)
pillText.Size = UDim2.new(1, -30, 1, 0)
pillText.Position = UDim2.fromOffset(28, 0)

--==================================================
-- NAVIGATION (rail для ПК/ландшафта, dock для портрета)
--==================================================

local TAB_DEFS = {
    {id = "home", name = "Home"},
    {id = "visuals", name = "ESP"},
    {id = "colors", name = "Colors"},
    {id = "players", name = "Players"},
    {id = "bots", name = "Bots"},
    {id = "launcher", name = "Launcher"},
    {id = "settings", name = "Settings"},
}

local pagesHolder = new("Frame", {
    Name = "Pages",
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    Parent = menu,
})

local rail = new("Frame", {
    Name = "Rail",
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
    Parent = menu,
})
round(rail, 16)
addStroke(rail, THEME.stroke, 1, 0.45)

local navPills = {}

-- Скользящая подсветка активной вкладки (рейл)
navPills.rail = new("Frame", {
    Name = "Pill",
    Size = UDim2.new(1, -16, 0, 42),
    Position = UDim2.fromOffset(8, 8),
    BackgroundColor3 = THEME.accentDim,
    BorderSizePixel = 0,
    ZIndex = 1,
    Parent = rail,
})
round(navPills.rail, 11)
navPills.bar = new("Frame", {
    Size = UDim2.fromOffset(3, 18),
    Position = UDim2.new(0, 6, 0.5, -9),
    BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0,
    Parent = navPills.rail,
})
round(navPills.bar, 2)

local railList = new("Frame", {
    Size = UDim2.new(1, 0, 0, 284),
    BackgroundTransparency = 1,
    ZIndex = 2,
    Parent = rail,
})
padding(railList, 8, 8, 8, 0)
new("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 4),
    Parent = railList,
})

local dock = new("Frame", {
    Name = "Dock",
    BackgroundColor3 = THEME.surface,
    BorderSizePixel = 0,
    Visible = false,
    Parent = menu,
})
round(dock, 18)
addStroke(dock, THEME.stroke, 1, 0.35)

-- Скользящая подсветка активной вкладки (нижняя панель)
navPills.dock = new("Frame", {
    Name = "Pill",
    Size = UDim2.new(1 / #TAB_DEFS, -(12 / #TAB_DEFS + 4), 1, -12),
    Position = UDim2.new(0, 6, 0, 6),
    BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0,
    ZIndex = 1,
    Parent = dock,
})
round(navPills.dock, 12)

local dockList = new("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ZIndex = 2,
    Parent = dock,
})
padding(dockList, 6, 6, 6, 6)
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 4),
    Parent = dockList,
})

local pages = {}
local railButtons, dockButtons = {}, {}
local currentTab = "home"

local function makePage(id)
    local page = new("ScrollingFrame", {
        Name = "Page_" .. id,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = THEME.accent,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
        Visible = false,
        Parent = pagesHolder,
    })
    new("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        Parent = page,
    })
    padding(page, 3, 3, 8, 8) -- запас под обводку (UIStroke рисуется снаружи рамки) и полосу прокрутки
    onAccent(function()
        page.ScrollBarImageColor3 = THEME.accent
    end)
    pages[id] = page
    return page
end

makePage("home")
makePage("visuals")
makePage("colors")
makePage("players")
makePage("launcher")
makePage("bots")
makePage("settings")

local function tabIndex(id)
    for i, def in ipairs(TAB_DEFS) do
        if def.id == id then return i end
    end
    return 1
end

local function selectTab(id)
    local prev = currentTab
    local dir = (tabIndex(id) >= tabIndex(prev)) and 1 or -1
    currentTab = id

    for pid, page in pairs(pages) do
        if pid ~= id then
            page.Visible = false
        end
    end

    -- Новая страница «въезжает» со стороны, зависящей от направления перехода
    local page = pages[id]
    if page then
        page.Position = UDim2.fromOffset(dir * 40, 0)
        page.Visible = true
        tween(page, {Position = UDim2.fromOffset(0, 0)}, 0.38, Enum.EasingStyle.Quint)
    end

    if refreshTabs then refreshTabs() end
    if id == "players" and refreshPlayers then refreshPlayers() end
end

refreshTabs = function()
    local idx = tabIndex(currentTab)

    navPills.rail.BackgroundColor3 = THEME.accentDim
    navPills.bar.BackgroundColor3 = THEME.accent
    navPills.dock.BackgroundColor3 = THEME.accent

    tween(navPills.rail, {Position = UDim2.fromOffset(8, 8 + (idx - 1) * 46)}, 0.4, Enum.EasingStyle.Back)
    tween(navPills.dock, {Position = UDim2.new((idx - 1) / #TAB_DEFS, 6 - (idx - 1) * 12 / #TAB_DEFS, 0, 6)}, 0.4, Enum.EasingStyle.Back)

    for _, def in ipairs(TAB_DEFS) do
        local active = (currentTab == def.id)

        local rb = railButtons[def.id]
        if rb then
            tween(rb, {TextColor3 = active and THEME.text or THEME.sub}, 0.2)
        end

        local db = dockButtons[def.id]
        if db then
            tween(db, {TextColor3 = active and Color3.new(1, 1, 1) or THEME.sub}, 0.2)
        end
    end
end

for i, def in ipairs(TAB_DEFS) do
    -- Rail
    local rb = new("TextButton", {
        Name = "Rail_" .. def.id,
        Text = def.name,
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = THEME.accentDim,
        BackgroundTransparency = 1,
        TextColor3 = THEME.sub,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        LayoutOrder = i,
        Parent = railList,
    })
    round(rb, 11)
    padding(rb, 18, 0, 0, 0)
    pressable(rb, 0.95)
    railButtons[def.id] = rb
    rb.Activated:Connect(function() selectTab(def.id) end)

    -- Dock
    local db = new("TextButton", {
        Name = "Dock_" .. def.id,
        Text = def.name,
        Size = UDim2.new(1 / #TAB_DEFS, -4, 1, 0),
        BackgroundColor3 = THEME.accent,
        BackgroundTransparency = 1,
        TextColor3 = THEME.sub,
        Font = Enum.Font.GothamBold,
        TextScaled = true,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        LayoutOrder = i,
        Parent = dockList,
    })
    round(db, 12)
    pressable(db, 0.92)
    new("UITextSizeConstraint", {MaxTextSize = 12, MinTextSize = 7, Parent = db})
    padding(db, 2, 4, 2, 4)
    dockButtons[def.id] = db
    db.Activated:Connect(function() selectTab(def.id) end)
end

onAccent(function()
    if refreshTabs then refreshTabs() end
end)

-- Низ рейла: кнопка Telegram + подсказка
local telegramRailBtn = new("TextButton", {
    Name = "TelegramBtn",
    Text = "Telegram",
    Size = UDim2.new(1, -16, 0, 34),
    Position = UDim2.new(0, 8, 1, -66),
    BackgroundColor3 = Color3.fromRGB(34, 110, 165),
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Parent = rail,
})
round(telegramRailBtn, 10)
hover(telegramRailBtn, Color3.fromRGB(34, 110, 165), Color3.fromRGB(48, 132, 192))
pressable(telegramRailBtn, 0.97)

local railHint = label(rail, "RShift — hide menu", 10, THEME.sub, Enum.Font.Gotham, Enum.TextXAlignment.Center)
railHint.Size = UDim2.new(1, -16, 0, 18)
railHint.Position = UDim2.new(0, 8, 1, -28)

--==================================================
-- TOASTS
--==================================================

local notify
do -- toast
local toast = new("TextLabel", {
    Name = "Toast",
    Size = UDim2.new(0.8, 0, 0, 34),
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 58),
    BackgroundColor3 = THEME.card,
    BackgroundTransparency = 1,
    TextTransparency = 1,
    Text = "",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    BorderSizePixel = 0,
    ZIndex = 50,
    Parent = menu,
})
round(toast, 12)
local toastStroke = addStroke(toast, THEME.accent, 1.5, 1)

local toastToken = 0
notify = function(text, color)
    toastToken += 1
    local token = toastToken
    toast.Text = tx(text)
    toastStroke.Color = color or THEME.accent
    toast.Position = UDim2.new(0.5, 0, 0, 50)
    tween(toast, {BackgroundTransparency = 0.03, TextTransparency = 0, Position = UDim2.new(0.5, 0, 0, 58)}, 0.18, Enum.EasingStyle.Back)
    tween(toastStroke, {Transparency = 0.15}, 0.15)
    task.delay(2.2, function()
        if token ~= toastToken or not toast.Parent then return end
        tween(toast, {BackgroundTransparency = 1, TextTransparency = 1}, 0.25)
        tween(toastStroke, {Transparency = 1}, 0.25)
    end)
end
end -- toast

--==================================================
-- SCREEN HELPERS + DRAG
--==================================================

local function getViewport()
    local cam = workspace.CurrentCamera
    if cam then
        return cam.ViewportSize
    end
    return Vector2.new(1280, 720)
end

local function clampToScreen(object, size)
    local vp = getViewport()
    if vp.X <= 0 or vp.Y <= 0 then return end

    local cx = object.Position.X.Scale * vp.X + object.Position.X.Offset
    local cy = object.Position.Y.Scale * vp.Y + object.Position.Y.Offset
    cx = math.clamp(cx, size.X / 2, math.max(size.X / 2, vp.X - size.X / 2))
    cy = math.clamp(cy, size.Y / 2, math.max(size.Y / 2, vp.Y - size.Y / 2))
    object.Position = UDim2.fromOffset(cx, cy)
end

-- Перетаскивание. Возвращает таблицу state: state.moved = true, если был реальный сдвиг
local function makeDraggable(object, handle, getSize)
    local state = {moved = false}
    local active = false
    local startInput
    local startCenter
    local activeTouch = false
    local endConnection

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            active = true
            state.moved = false
            activeTouch = (input.UserInputType == Enum.UserInputType.Touch)

            local vp = getViewport()
            startInput = input.Position
            startCenter = Vector2.new(
                object.Position.X.Scale * vp.X + object.Position.X.Offset,
                object.Position.Y.Scale * vp.Y + object.Position.Y.Offset
            )

            if endConnection then
                endConnection:Disconnect()
            end

            endConnection = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    active = false
                    if endConnection then
                        endConnection:Disconnect()
                        endConnection = nil
                    end
                end
            end)
        end
    end)

    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if not active then return end

        local isMouse = not activeTouch
            and input.UserInputType == Enum.UserInputType.MouseMovement
        local isTouch = activeTouch
            and input.UserInputType == Enum.UserInputType.Touch

        if isMouse or isTouch then
            local delta = input.Position - startInput
            if delta.Magnitude > 6 then
                state.moved = true
            end

            local vp = getViewport()
            local size = getSize()

            local cx = math.clamp(startCenter.X + delta.X, size.X / 2, math.max(size.X / 2, vp.X - size.X / 2))
            local cy = math.clamp(startCenter.Y + delta.Y, size.Y / 2, math.max(size.Y / 2, vp.Y - size.Y / 2))

            object.Position = UDim2.fromOffset(cx, cy)
        end
    end))

    return state
end

--==================================================
-- LAUNCHER OBJECTS (плавающая кнопка / полоска снизу)
--==================================================

-- Плавающая кнопка: одна фигура (фон + градиент + обводка), форма задаётся радиусом в долях стороны
local ball = new("TextButton", {
    Name = "LauncherBall",
    Text = "",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.07, 0.4),
    Size = UDim2.fromOffset(ballSize, ballSize),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Visible = false,
    ZIndex = 5,
    Parent = uiRoot,
})
local ballScale = pressable(ball, 0.9)
local ballCorner = new("UICorner", {CornerRadius = UDim.new(0.5, 0), Parent = ball})
accentGradient(ball, 45)
local ballStroke = addStroke(ball, Color3.new(1, 1, 1), 2, 0.55)

local ballText = label(ball, "K", 28, Color3.new(1, 1, 1), Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
ballText.Name = "BallText"
ballText.Size = UDim2.fromScale(1, 1)
ballText.ZIndex = 6
ballText.TextTruncate = Enum.TextTruncate.None

-- Точка статуса ESP на кнопке
local ballDot = new("Frame", {
    Name = "StatusDot",
    Size = UDim2.fromOffset(12, 12),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.84, 0.16),
    BackgroundColor3 = THEME.off,
    BorderSizePixel = 0,
    ZIndex = 7,
    Parent = ball,
})
round(ballDot, 6)
addStroke(ballDot, THEME.bg, 2, 0)

-- Форма: circle — идеальный круг, rounded — сильно скруглённый квадрат, square — острые углы.
-- Радиус задаётся долей стороны (не пикселями), поэтому не «уплывает» при смене размера.
local function applyBallStyle(corner, txt, px, shape, tw, stroke)
    if shape == "circle" then
        corner.CornerRadius = UDim.new(0.5, 0)
    elseif shape == "rounded" then
        corner.CornerRadius = UDim.new(0.45, 0)
    else
        corner.CornerRadius = UDim.new(0, 0)
    end
    -- Обводка UIStroke по умолчанию скругляет углы: для квадрата делаем острые
    if stroke then
        stroke.LineJoinMode = (shape == "square") and Enum.LineJoinMode.Miter or Enum.LineJoinMode.Round
    end
    txt.Text = tw and "TW" or "K"
    txt.TextSize = math.floor(px * (tw and 0.36 or 0.5))
end

-- на всякий случай переприменяем форму при любом изменении размера
ball:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
    applyBallStyle(ballCorner, ballText, ballSize, ballShape, twMark, ballStroke)
end)

-- Белая плавная полоска снизу экрана (как индикатор жестов): нажми или потяни вверх
local launcherBar = new("TextButton", {
    Name = "LauncherBar",
    Text = "",
    AnchorPoint = Vector2.new(0.5, 1),
    Position = UDim2.new(0.5, 0, 1, -4),
    Size = UDim2.fromOffset(210, 34),
    BackgroundTransparency = 1,
    AutoButtonColor = false,
    Visible = false,
    ZIndex = 5,
    Parent = uiRoot,
})

local barPill = new("Frame", {
    Name = "Pill",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(140, 6),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BackgroundTransparency = 0.12,
    BorderSizePixel = 0,
    ZIndex = 5,
    Parent = launcherBar,
})
round(barPill, 3)
addStroke(barPill, Color3.new(0, 0, 0), 1, 0.8)

local barStartY
launcherBar.MouseEnter:Connect(function()
    tween(barPill, {Size = UDim2.fromOffset(168, 8), BackgroundTransparency = 0}, 0.15)
end)
launcherBar.MouseLeave:Connect(function()
    tween(barPill, {Size = UDim2.fromOffset(140, 6), BackgroundTransparency = 0.12}, 0.15)
end)
launcherBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        barStartY = input.Position.Y
        tween(barPill, {Size = UDim2.fromOffset(168, 8), BackgroundTransparency = 0}, 0.1)
    end
end)
launcherBar.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        barStartY = nil
        tween(barPill, {Size = UDim2.fromOffset(140, 6), BackgroundTransparency = 0.12}, 0.15)
    end
end)
-- Свайп вверх по полоске открывает меню
table.insert(connections, UserInputService.InputChanged:Connect(function(input)
    if barStartY and (input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseMovement) then
        if barStartY - input.Position.Y > 28 then
            barStartY = nil
            if setMenuOpen then setMenuOpen(true) end
        end
    end
end))

-- Показ / скрытие лаунчеров (с анимацией появления)
refreshLauncher = function()
    local open = menu.Visible
    local showBall = alive and launcherMode == "ball" and not open
    local showBar = alive and launcherMode == "bar" and not open

    if showBall then
        if not ball.Visible then
            applyBallStyle(ballCorner, ballText, ballSize, ballShape, twMark, ballStroke)
            ball.Size = UDim2.fromOffset(ballSize, ballSize)
            ball.Visible = true
            ballScale.Scale = 0.3
            tween(ballScale, {Scale = 1}, 0.45, Enum.EasingStyle.Back)
        end
    else
        ball.Visible = false
    end

    if showBar then
        if not launcherBar.Visible then
            launcherBar.Visible = true
            launcherBar.Position = UDim2.new(0.5, 0, 1, 30)
            tween(launcherBar, {Position = UDim2.new(0.5, 0, 1, -4)}, 0.45, Enum.EasingStyle.Back)
        end
    else
        launcherBar.Visible = false
    end
end

-- Открытие/закрытие меню: «выплывающий» масштаб + затемнение
local menuToken = 0

setMenuOpen = function(open)
    open = open and true or false
    menuToken += 1
    local token = menuToken
    local base = uiScale:GetAttribute("Base") or uiScale.Scale

    if open then
        clampToScreen(menu, Vector2.new(currentBase.W, currentBase.H) * base)
        menu.Visible = true
        refreshLauncher()

        uiScale.Scale = base * 0.88
        veil.Visible = true
        veil.BackgroundTransparency = 0.5
        tween(uiScale, {Scale = base}, 0.42, Enum.EasingStyle.Back)
        tween(veil, {BackgroundTransparency = 1}, 0.3)

        task.delay(0.35, function()
            if token == menuToken then
                veil.Visible = false
            end
        end)
    else
        if not menu.Visible then
            refreshLauncher()
            return
        end

        veil.Visible = true
        tween(uiScale, {Scale = base * 0.9}, 0.2)
        tween(veil, {BackgroundTransparency = 0.15}, 0.18)

        task.delay(0.2, function()
            if token ~= menuToken then return end
            menu.Visible = false
            veil.Visible = false
            veil.BackgroundTransparency = 1
            uiScale.Scale = base
            refreshLauncher()
        end)
    end
end

toggleMenu = function()
    setMenuOpen(not menu.Visible)
end

-- Значения, которыми секции ниже обмениваются (секции завёрнуты в do...end,
-- чтобы не упереться в лимит локальных переменных Luau)
local stat = {}
local perfGraph = {}
local setStatus
local applyLayout
local refreshPaths

do -- widgets + pages
--==================================================
-- WIDGETS
--==================================================

-- Заголовок раздела
local function sectionLabel(parent, text, order)
    local l = label(parent, text, 11, THEME.sub, Enum.Font.GothamBold)
    l.Size = UDim2.new(1, 0, 0, 18)
    l.LayoutOrder = order
    padding(l, 4, 0, 0, 0)
    return l
end

local function makeCard(parent, order, height)
    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = parent,
    })
    round(card, 12)
    addStroke(card, THEME.stroke, 1, 0.4)
    return card
end

-- Визуальный переключатель. Возвращает {Set, Get, Init}
local function makeSwitch(parent)
    local track = new("Frame", {
        Size = UDim2.fromOffset(44, 24),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        BackgroundColor3 = THEME.off,
        BorderSizePixel = 0,
        Parent = parent,
    })
    round(track, 12)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(18, 18),
        Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Parent = track,
    })
    round(knob, 9)

    local state = false
    local api = {}

    local function paint(instant)
        local c = state and THEME.accent or THEME.off
        local p = state and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
        if instant then
            track.BackgroundColor3 = c
            knob.Position = p
        else
            tween(track, {BackgroundColor3 = c}, 0.2)
            tween(knob, {Position = p}, 0.32, Enum.EasingStyle.Back)
        end
    end

    function api.Set(value, instant)
        state = value and true or false
        paint(instant)
    end

    function api.Get()
        return state
    end

    function api.Init(value)
        state = value and true or false
        onAccent(function() paint(true) end)
    end

    return api
end

-- Строка-переключатель. getter() -> bool, setter(bool). key — ключ синхронизации (общий для нескольких виджетов).
local function toggleRow(parent, order, titleText, subText, height, getter, setter, key)
    local k = key or ("row_" .. tostring(order) .. "_" .. titleText)

    local row = new("TextButton", {
        Name = "Row",
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = THEME.card,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = parent,
    })
    round(row, 12)
    local rowStroke = addStroke(row, THEME.stroke, 1, 0.4)

    hover(row, THEME.card, THEME.cardHover)
    pressable(row, 0.985)

    local t = label(row, titleText, 13, THEME.text, Enum.Font.GothamBold)
    t.Size = UDim2.new(1, -76, 0, 18)
    local titleY = subText and math.floor((height - 34) / 2) or math.floor((height - 18) / 2)
    t.Position = UDim2.fromOffset(14, titleY)

    if subText then
        local s = label(row, subText, 10, THEME.sub)
        s.Size = UDim2.new(1, -76, 0, 14)
        s.Position = UDim2.fromOffset(14, titleY + 19)
    end

    local sw = makeSwitch(row)
    local state = getter() and true or false
    sw.Init(state)
    local api = {Row = row}

    local function paintStroke()
        tween(rowStroke, {
            Color = state and THEME.accent or THEME.stroke,
            Transparency = state and 0.3 or 0.4,
        }, 0.15)
    end

    function api.Set(value, silent)
        state = value and true or false
        sw.Set(state)
        paintStroke()
        if not silent and setter then
            setter(state)
        end
    end

    function api.Get()
        return state
    end

    row.Activated:Connect(function()
        api.Set(not state)
        Sync.run(k)
    end)

    onAccent(function()
        rowStroke.Color = state and THEME.accent or THEME.stroke
        rowStroke.Transparency = state and 0.3 or 0.4
    end)

    Sync.add(k, function()
        api.Set(getter(), true)
    end)

    return api
end

-- Ползунок. getter() -> число, setter(число), formatter(v) -> текст справа
local function sliderRow(parent, order, titleText, minV, maxV, step, getter, formatter, setter, scroller, key)
    local k = key or ("slider_" .. tostring(order) .. "_" .. titleText)

    local row = makeCard(parent, order, 58)
    row.Name = "Slider"

    local t = label(row, titleText, 13, THEME.text, Enum.Font.GothamBold)
    t.Size = UDim2.new(0.6, -14, 0, 18)
    t.Position = UDim2.fromOffset(14, 9)

    local valueLabel = label(row, "", 12, THEME.accent, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
    valueLabel.Size = UDim2.new(0.4, -14, 0, 18)
    valueLabel.Position = UDim2.new(0.6, 0, 0, 9)

    local hit = new("TextButton", {
        Text = "",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -32, 0, 26),
        Position = UDim2.fromOffset(16, 28),
        Parent = row,
    })

    local bar = new("Frame", {
        Size = UDim2.new(1, 0, 0, 6),
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = THEME.off,
        BorderSizePixel = 0,
        Parent = hit,
    })
    round(bar, 3)

    local fill = new("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = THEME.accent,
        BorderSizePixel = 0,
        Parent = bar,
    })
    round(fill, 3)

    local knob = new("Frame", {
        Size = UDim2.fromOffset(18, 18),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = bar,
    })
    new("UICorner", {CornerRadius = UDim.new(0.5, 0), Parent = knob})

    onAccent(function()
        fill.BackgroundColor3 = THEME.accent
        valueLabel.TextColor3 = THEME.accent
    end)

    local value = getter()

    local function apply(v, silent)
        value = v
        local a = (v - minV) / (maxV - minV)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.fromScale(a, 0.5)
        valueLabel.Text = formatter(v)
        if not silent and setter then
            setter(v)
            Sync.run(k)
        end
    end

    local dragging = false

    local function setFromX(x)
        local w = bar.AbsoluteSize.X
        if w <= 0 then return end
        local a = math.clamp((x - bar.AbsolutePosition.X) / w, 0, 1)
        local v = minV + a * (maxV - minV)
        v = math.clamp(math.floor(v / step + 0.5) * step, minV, maxV)
        if v ~= value then
            apply(v)
        end
    end

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            if scroller then scroller.ScrollingEnabled = false end
            tween(knob, {Size = UDim2.fromOffset(26, 26)}, 0.15, Enum.EasingStyle.Back)
            setFromX(input.Position.X)
        end
    end)

    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
            setFromX(input.Position.X)
        end
    end))

    table.insert(connections, UserInputService.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            if scroller then scroller.ScrollingEnabled = true end
            tween(knob, {Size = UDim2.fromOffset(18, 18)}, 0.25, Enum.EasingStyle.Back)
        end
    end))

    apply(value, true)

    Sync.add(k, function()
        apply(getter(), true)
    end)
    L.watch(function()
        valueLabel.Text = formatter(value)
    end)

    return {Set = apply, Get = function() return value end}
end

local function pillButton(parent, text, size)
    local b = new("TextButton", {
        Text = text,
        Size = size,
        BackgroundColor3 = THEME.cardHover,
        TextColor3 = THEME.sub,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Parent = parent,
    })
    round(b, 10)
    pressable(b, 0.92)
    return b
end

-- Сегментированный выбор со скользящей подсветкой. defs = {{id, текст}, ...}
local function makeSegmented(parent, order, defs, getter, setter, key)
    local k = key or ("seg_" .. tostring(order) .. "_" .. defs[1][1])

    local bar = new("Frame", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = parent,
    })
    round(bar, 12)
    addStroke(bar, THEME.stroke, 1, 0.4)

    local inner = new("Frame", {
        Size = UDim2.new(1, -8, 1, -8),
        Position = UDim2.fromOffset(4, 4),
        BackgroundTransparency = 1,
        Parent = bar,
    })

    local n = #defs

    local pill = new("Frame", {
        Size = UDim2.new(1 / n, -4, 1, 0),
        BackgroundColor3 = THEME.accent,
        BorderSizePixel = 0,
        ZIndex = 1,
        Parent = inner,
    })
    round(pill, 11)

    local buttons = {}
    local index = {}
    local current
    local placed = false
    local api = {}

    local function paint(instant)
        if not current then return end
        local pos = UDim2.new(((index[current] or 1) - 1) / n, 0, 0, 0)
        pill.BackgroundColor3 = THEME.accent
        if instant or not placed then
            pill.Position = pos
            placed = true
        else
            tween(pill, {Position = pos}, 0.34, Enum.EasingStyle.Back)
        end
        for id, btn in pairs(buttons) do
            tween(btn, {TextColor3 = (id == current) and Color3.new(1, 1, 1) or THEME.sub}, 0.18)
        end
    end

    for i, def in ipairs(defs) do
        local b = new("TextButton", {
            Text = def[2],
            Size = UDim2.new(1 / n, -4, 1, 0),
            Position = UDim2.new((i - 1) / n, 0, 0, 0),
            BackgroundTransparency = 1,
            TextColor3 = THEME.sub,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            ZIndex = 2,
            Parent = inner,
        })
        buttons[def[1]] = b
        index[def[1]] = i
        pressable(b, 0.94)
        b.Activated:Connect(function()
            current = def[1]
            paint()
            if setter then setter(def[1]) end
            Sync.run(k)
        end)
    end

    function api.Set(id)
        current = id
        paint()
    end

    onAccent(function() paint(true) end)

    current = getter()
    paint(true)

    Sync.add(k, function()
        api.Set(getter())
    end)

    return api
end

-- Палитра цветов + поле HEX. getColor() -> Color3|nil, setColor(Color3), canApply() -> bool|nil
local SWATCHES = {
    Color3.fromRGB(255, 60, 60), Color3.fromRGB(255, 140, 40), Color3.fromRGB(255, 220, 50),
    Color3.fromRGB(80, 220, 100), Color3.fromRGB(50, 180, 255), Color3.fromRGB(140, 80, 255),
    Color3.fromRGB(255, 80, 180), Color3.fromRGB(255, 255, 255), Color3.fromRGB(180, 180, 190),
    Color3.fromRGB(40, 40, 50), Color3.fromRGB(0, 255, 180), Color3.fromRGB(255, 100, 255),
}

local function paletteCard(parent, order, getColor, setColor, key, canApply)
    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = parent,
    })
    round(card, 12)
    addStroke(card, THEME.stroke, 1, 0.4)
    padding(card, 10, 10, 10, 10)
    new("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 10),
        Parent = card,
    })

    local grid = new("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Parent = card,
    })
    new("UIGridLayout", {
        CellSize = UDim2.fromOffset(44, 36),
        CellPadding = UDim2.fromOffset(8, 8),
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = grid,
    })

    local hexRow = new("Frame", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = THEME.bg,
        BorderSizePixel = 0,
        LayoutOrder = 2,
        Parent = card,
    })
    round(hexRow, 10)

    local hexPreview = new("Frame", {
        Size = UDim2.fromOffset(24, 24),
        Position = UDim2.fromOffset(8, 7),
        BackgroundColor3 = THEME.off,
        BorderSizePixel = 0,
        Parent = hexRow,
    })
    round(hexPreview, 7)

    local hexBox = new("TextBox", {
        Size = UDim2.new(1, -52, 1, -10),
        Position = UDim2.fromOffset(42, 5),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = "Custom color: #RRGGBB + Enter",
        PlaceholderColor3 = THEME.sub,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamMedium,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        Parent = hexRow,
    })

    local entries = {}

    local function refresh()
        local selected = getColor()
        for _, e in ipairs(entries) do
            local isSel = selected ~= nil and e.color == selected
            tween(e.stroke, {Transparency = isSel and 0 or 0.75}, 0.12)
            e.stroke.Thickness = isSel and 2.5 or 1.5
        end
        hexPreview.BackgroundColor3 = selected or THEME.off
        if selected == nil then
            hexBox.Text = ""
        end
    end

    local function apply(col)
        if canApply and not canApply() then return end
        setColor(col)
        Sync.run(key)
    end

    for i, col in ipairs(SWATCHES) do
        local btn = new("TextButton", {
            Text = "",
            BackgroundColor3 = col,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            LayoutOrder = i,
            Parent = grid,
        })
        round(btn, 10)
        local st = addStroke(btn, Color3.new(1, 1, 1), 1.5, 0.75)
        pressable(btn, 0.88)
        entries[#entries + 1] = {stroke = st, color = col}
        btn.Activated:Connect(function()
            apply(col)
        end)
    end

    hexBox.FocusLost:Connect(function(enterPressed)
        if not enterPressed then return end
        local hex = string.match(hexBox.Text, "#?(%x%x%x%x%x%x)")
        if not hex then
            notify("Invalid HEX, example: #8C5FFF", THEME.bad)
            return
        end
        apply(Color3.fromRGB(
            tonumber(string.sub(hex, 1, 2), 16),
            tonumber(string.sub(hex, 3, 4), 16),
            tonumber(string.sub(hex, 5, 6), 16)
        ))
        hexBox.Text = "#" .. string.upper(hex)
    end)

    Sync.add(key, refresh)
    refresh()
    return {Refresh = refresh}
end


--==================================================
-- HOME PAGE (панель управления)
--==================================================
do -- HOME PAGE

-- Сверху: профиль игрока, FPS и пинг
do -- profile
-- Профиль + FPS / Ping
local profile = makeCard(pages.home, 1, 70)
profile.Name = "PlayerProfile"

local avatar = new("ImageLabel", {
    Name = "Avatar",
    Size = UDim2.fromOffset(48, 48),
    Position = UDim2.fromOffset(11, 11),
    BackgroundColor3 = THEME.off,
    BorderSizePixel = 0,
    Image = "",
    Parent = profile,
})
round(avatar, 24)
local avatarStroke = addStroke(avatar, THEME.accent, 2, 0.2)
onAccent(function()
    avatarStroke.Color = THEME.accent
end)

local displayNameLabel = label(profile, "", 14, THEME.text, Enum.Font.GothamBold)
displayNameLabel.Text = me.DisplayName
displayNameLabel:SetAttribute("NoI18n", true)
displayNameLabel.Name = "DisplayName"
displayNameLabel.Size = UDim2.new(1, -190, 0, 20)
displayNameLabel.Position = UDim2.fromOffset(68, 16)

local usernameLabel = label(profile, "", 11, THEME.sub)
usernameLabel.Text = "@" .. me.Name
usernameLabel:SetAttribute("NoI18n", true)
usernameLabel.Name = "Username"
usernameLabel.Size = UDim2.new(1, -190, 0, 16)
usernameLabel.Position = UDim2.fromOffset(68, 38)

local function makeChip(yOffset)
    local chip = new("TextLabel", {
        Size = UDim2.fromOffset(98, 24),
        Position = UDim2.new(1, -108, 0, yOffset),
        BackgroundColor3 = THEME.bg,
        BorderSizePixel = 0,
        Text = "...",
        TextColor3 = THEME.good,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        Parent = profile,
    })
    round(chip, 8)
    return chip
end

perfGraph.fpsLabel = makeChip(9)
perfGraph.fpsLabel.Name = "FPS"
perfGraph.fpsLabel.Text = "FPS: ..."
perfGraph.pingLabel = makeChip(37)
perfGraph.pingLabel.Name = "Ping"
perfGraph.pingLabel.Text = tx("Ping: ...")

perfGraph.fpsColor = function(fps)
    if fps >= 50 then
        return THEME.good
    elseif fps >= 31 then
        return THEME.warn
    else
        return THEME.bad
    end
end

perfGraph.pingColor = function(ping)
    if ping <= 80 then
        return THEME.good
    elseif ping <= 150 then
        return THEME.warn
    else
        return THEME.bad
    end
end

task.spawn(function()
    local ok, thumbnail = pcall(function()
        return Players:GetUserThumbnailAsync(
            me.UserId,
            Enum.ThumbnailType.HeadShot,
            Enum.ThumbnailSize.Size100x100
        )
    end)

    if ok and alive and avatar.Parent then
        avatar.Image = thumbnail
    end
end)

end -- profile

do -- hero
-- Hero: главный переключатель ESP
local hero = new("TextButton", {
    Name = "Hero",
    Size = UDim2.new(1, 0, 0, 108),
    BackgroundColor3 = THEME.card,
    Text = "",
    AutoButtonColor = false,
    BorderSizePixel = 0,
    LayoutOrder = 2,
    Parent = pages.home,
})
round(hero, 16)
hero.ClipsDescendants = true
pressable(hero, 0.985)
local heroStroke = addStroke(hero, THEME.stroke, 1, 0.3)

local heroGlow = new("Frame", {
    Name = "Glow",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Parent = hero,
})
round(heroGlow, 16)
accentGradient(heroGlow, 25)

local heroTitle = label(hero, "Skeleton ESP", 21, Color3.new(1, 1, 1), Enum.Font.GothamBlack)
heroTitle.Size = UDim2.new(1, -110, 0, 28)
heroTitle.Position = UDim2.fromOffset(18, 26)

local heroSub = label(hero, "Tap to enable", 12, Color3.fromRGB(205, 205, 225), Enum.Font.GothamMedium)
heroSub.Size = UDim2.new(1, -110, 0, 18)
heroSub.Position = UDim2.fromOffset(18, 58)

local powerRing = new("Frame", {
    Size = UDim2.fromOffset(58, 58),
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -18, 0.5, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Parent = hero,
})
round(powerRing, 29)
local ringStroke = addStroke(powerRing, Color3.new(1, 1, 1), 3, 0.35)

local powerDot = new("Frame", {
    Size = UDim2.fromOffset(26, 26),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Parent = powerRing,
})
round(powerDot, 13)

hero.MouseEnter:Connect(function()
    tween(heroStroke, {Transparency = 0}, 0.12)
end)
hero.MouseLeave:Connect(function()
    tween(heroStroke, {Transparency = 0.3}, 0.12)
end)


-- Статус ESP: hero, пилюля в шапке, точка на кнопке-лаунчере
local statusPulse
local heroWasOn = false

-- Волна от кнопки питания при включении ESP
local function heroRipple()
    local r = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(58, 58),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = powerRing,
    })
    round(r, 100)
    local st = addStroke(r, Color3.new(1, 1, 1), 3, 0.15)
    tween(r, {Size = UDim2.fromOffset(150, 150)}, 0.7, Enum.EasingStyle.Quint)
    tween(st, {Transparency = 1}, 0.7)
    task.delay(0.8, function()
        r:Destroy()
    end)
end

setStatus = function(isOn)
    if isOn and not heroWasOn then
        heroRipple()
    end
    heroWasOn = isOn

    tween(heroGlow, {BackgroundTransparency = isOn and 0.1 or 1}, 0.25)
    tween(powerDot, {BackgroundTransparency = isOn and 0 or 1}, 0.2)
    tween(ringStroke, {Transparency = isOn and 0 or 0.35}, 0.2)
    setText(heroSub, isOn and "Active — tap to disable" or "Tap to enable")

    setText(pillText, isOn and "ESP ON" or "ESP OFF")
    tween(pillStroke, {Color = isOn and THEME.good or THEME.stroke}, 0.2)

    local dotColor = isOn and THEME.good or THEME.off
    tween(pillDot, {BackgroundColor3 = dotColor}, 0.2)
    tween(ballDot, {BackgroundColor3 = dotColor}, 0.2)

    if statusPulse then
        statusPulse:Cancel()
        statusPulse = nil
    end
    pillDot.BackgroundTransparency = 0

    if isOn then
        statusPulse = TweenService:Create(
            pillDot,
            TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            {BackgroundTransparency = 0.6}
        )
        statusPulse:Play()
    end
end

setEnabledFromUI = function(value)
    enabled = value and true or false
    if onSkeletonToggled then
        onSkeletonToggled(enabled)
    else
        setStatus(enabled)
    end
end

hero.Activated:Connect(function()
    setEnabledFromUI(not enabled)
end)

statusPill.Activated:Connect(function()
    setEnabledFromUI(not enabled)
end)

end -- hero

do -- stats
-- Статистика
local statsRow = new("Frame", {
    Name = "Stats",
    Size = UDim2.new(1, 0, 0, 62),
    BackgroundTransparency = 1,
    LayoutOrder = 3,
    Parent = pages.home,
})
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 8),
    Parent = statsRow,
})

local function statCard(order, caption)
    local card = new("Frame", {
        Size = UDim2.new(1 / 3, -6, 1, 0),
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = statsRow,
    })
    round(card, 12)
    addStroke(card, THEME.stroke, 1, 0.4)

    local v = label(card, "0", 20, THEME.text, Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
    v.Size = UDim2.new(1, 0, 0, 26)
    v.Position = UDim2.fromOffset(0, 8)

    local c = label(card, caption, 10, THEME.sub, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
    c.Size = UDim2.new(1, 0, 0, 14)
    c.Position = UDim2.fromOffset(0, 36)
    return v
end

stat.players = statCard(1, "Players")
stat.tracked = statCard(2, "Tracked")
stat.range = statCard(3, "Range")
Sync.add("maxDist", function()
    stat.range.Text = (maxDistValue >= 2000) and "∞" or tostring(maxDistValue)
end)
stat.range.Text = (maxDistValue >= 2000) and "∞" or tostring(maxDistValue)

end -- stats

do -- performance
-- Производительность: живой график FPS и Ping
sectionLabel(pages.home, "Performance", 4)

local perfCard = makeCard(pages.home, 5, 158)

do
    local fpsValue = label(perfCard, "--", 24, THEME.text, Enum.Font.GothamBlack)
    fpsValue.Size = UDim2.fromOffset(90, 28)
    fpsValue.Position = UDim2.fromOffset(14, 10)
    local fpsCap = label(perfCard, "FPS", 10, THEME.accent, Enum.Font.GothamBold)
    fpsCap.Size = UDim2.fromOffset(60, 14)
    fpsCap.Position = UDim2.fromOffset(14, 38)
    onAccent(function()
        fpsCap.TextColor3 = THEME.accent
    end)

    local pingValue = label(perfCard, "--", 24, THEME.text, Enum.Font.GothamBlack, Enum.TextXAlignment.Right)
    pingValue.Size = UDim2.fromOffset(110, 28)
    pingValue.Position = UDim2.new(1, -124, 0, 10)
    local pingCap = label(perfCard, "Ping, ms", 10, THEME.warn, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
    pingCap.Size = UDim2.fromOffset(110, 14)
    pingCap.Position = UDim2.new(1, -124, 0, 38)

    local plot = new("Frame", {
        Position = UDim2.fromOffset(12, 60),
        Size = UDim2.new(1, -24, 0, 86),
        BackgroundColor3 = THEME.bg,
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = perfCard,
    })
    round(plot, 10)
    addStroke(plot, THEME.stroke, 1, 0.5)

    for i = 1, 3 do
        new("Frame", {
            Position = UDim2.new(0, 0, i / 4, 0),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = THEME.stroke,
            BackgroundTransparency = 0.55,
            BorderSizePixel = 0,
            Parent = plot,
        })
    end

    local N = 40
    local fpsHist, pingHist = {}, {}
    local fpsSeg, pingSeg = {}, {}

    local function makeSeg(color)
        local f = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            Visible = false,
            ZIndex = 2,
            Parent = plot,
        })
        return f
    end
    for i = 1, N - 1 do
        fpsSeg[i] = makeSeg(THEME.accent)
        pingSeg[i] = makeSeg(THEME.warn)
    end
    onAccent(function()
        for i = 1, N - 1 do
            fpsSeg[i].BackgroundColor3 = THEME.accent
        end
    end)

    local function drawSeries(hist, segs, maxV)
        local w, hgt = plot.AbsoluteSize.X, plot.AbsoluteSize.Y
        if w <= 0 or hgt <= 0 then return end

        local count = #hist
        local offset = N - count

        for i = 1, N - 1 do
            local seg = segs[i]
            local k = i - offset
            local a, b = hist[k], hist[k + 1]
            if k >= 1 and a and b then
                local x1 = (i - 1) / (N - 1) * w
                local x2 = i / (N - 1) * w
                local y1 = hgt - 3 - math.clamp(a / maxV, 0, 1) * (hgt - 6)
                local y2 = hgt - 3 - math.clamp(b / maxV, 0, 1) * (hgt - 6)
                local dx, dy = x2 - x1, y2 - y1

                seg.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
                seg.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 1, 2)
                seg.Rotation = math.deg(math.atan2(dy, dx))
                seg.Visible = true
            elseif seg.Visible then
                seg.Visible = false
            end
        end
    end

    local lastPing = 0

    -- Вызывается из цикла обновления (раз в 0.25 с, пока открыта вкладка Home)
    function perfGraph.push(fps, ping)
        if ping then lastPing = ping end

        fpsHist[#fpsHist + 1] = fps
        pingHist[#pingHist + 1] = lastPing
        if #fpsHist > N then
            table.remove(fpsHist, 1)
            table.remove(pingHist, 1)
        end

        fpsValue.Text = tostring(fps)
        fpsValue.TextColor3 = perfGraph.fpsColor(fps)
        pingValue.Text = ping and tostring(ping) or tx("N/A")
        pingValue.TextColor3 = ping and perfGraph.pingColor(ping) or THEME.sub

        drawSeries(fpsHist, fpsSeg, 120)
        drawSeries(pingHist, pingSeg, 250)
    end
end

end -- performance

end -- HOME PAGE


--==================================================
-- ESP PAGE
--==================================================
do -- ESP PAGE

-- Живое превью: показывает, как выглядит ESP при текущих настройках
local previewCard = makeCard(pages.visuals, 1, 180)
previewCard.Name = "PreviewCard"

local previewTitle = label(previewCard, "Live preview", 11, THEME.sub, Enum.Font.GothamBold)
previewTitle.Size = UDim2.new(0.5, -14, 0, 14)
previewTitle.Position = UDim2.fromOffset(14, 10)

local figure = new("Frame", {
    Name = "Figure",
    Size = UDim2.fromOffset(100, 124),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.25, 0, 0.5, 10),
    BackgroundTransparency = 1,
    Parent = previewCard,
})

local previewBones = {}
local function previewSegment(x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    local f = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
        Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 3),
        Rotation = math.deg(math.atan2(dy, dx)),
        BackgroundColor3 = THEME.accent,
        BorderSizePixel = 0,
        Parent = figure,
    })
    round(f, 2)
    previewBones[#previewBones + 1] = {frame = f, len = math.sqrt(dx * dx + dy * dy)}
end

previewSegment(50, 30, 50, 42)
previewSegment(36, 46, 64, 46)
previewSegment(50, 42, 50, 76)
previewSegment(44, 76, 56, 76)
previewSegment(36, 46, 28, 62)
previewSegment(28, 62, 26, 76)
previewSegment(64, 46, 72, 62)
previewSegment(72, 62, 74, 76)
previewSegment(44, 76, 42, 98)
previewSegment(42, 98, 41, 118)
previewSegment(56, 76, 58, 98)
previewSegment(58, 98, 59, 118)

local previewHead = new("Frame", {
    Size = UDim2.fromOffset(22, 22),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromOffset(50, 22),
    BackgroundTransparency = 1,
    Parent = figure,
})
round(previewHead, 11)
local previewHeadStroke = addStroke(previewHead, THEME.accent, 2, 0)

local previewName = label(figure, "Player", 11, THEME.accent, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
previewName.Size = UDim2.fromOffset(100, 14)
previewName.Position = UDim2.fromOffset(0, -10)
previewName.TextTruncate = Enum.TextTruncate.None

local previewHpBack = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.fromOffset(50, 5),
    Size = UDim2.fromOffset(44, 5),
    BackgroundColor3 = Color3.fromRGB(10, 10, 14),
    BorderSizePixel = 0,
    Parent = figure,
})
round(previewHpBack, 3)
local previewHpFill = new("Frame", {
    Position = UDim2.fromOffset(1, 1),
    Size = UDim2.fromOffset(30, 3),
    BackgroundColor3 = THEME.good,
    BorderSizePixel = 0,
    Parent = previewHpBack,
})
round(previewHpFill, 2)

local previewTracer = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.fromOffset(50, 78),
    Size = UDim2.fromOffset(2, 64),
    BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0,
    Parent = figure,
})

refreshPreview = function()
    local color = rainbowEnabled and currentRainbow or allColor or enemyColor or teammateColor or THEME.accent
    for _, bone in ipairs(previewBones) do
        bone.frame.Visible = showLines
        bone.frame.BackgroundColor3 = color
        bone.frame.Size = UDim2.fromOffset(bone.len, lineThickness + 1)
    end
    previewHead.Visible = showHeads
    previewHeadStroke.Color = color
    previewHeadStroke.Thickness = lineThickness

    local text = ""
    if showNames then text = tx("Player") end
    if showDistance then
        text = text .. (showNames and "  " or "") .. "[42" .. tx("m") .. "]"
    end
    previewName.Text = text
    previewName.Visible = showNames or showDistance
    previewName.TextColor3 = color

    previewHpBack.Visible = showHealth
    previewTracer.Visible = showTracers
    previewTracer.BackgroundColor3 = color
end

Sync.add(nil, refreshPreview)
onAccent(refreshPreview)
L.watch(refreshPreview)

local toggleCol = new("Frame", {
    Size = UDim2.new(0.5, -18, 1, -28),
    Position = UDim2.new(0.5, 4, 0, 14),
    BackgroundTransparency = 1,
    Parent = previewCard,
})
new("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 8),
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Parent = toggleCol,
})

toggleRow(toggleCol, 1, "Names", nil, 44, function() return showNames end, function(v) showNames = v end, "names")
toggleRow(toggleCol, 2, "Heads", nil, 44, function() return showHeads end, function(v) showHeads = v end, "heads")
toggleRow(toggleCol, 3, "Lines", nil, 44, function() return showLines end, function(v) showLines = v end, "lines")

sectionLabel(pages.visuals, "Display", 4)

toggleRow(pages.visuals, 5, "Health bar", "Health bar above the name", 56,
    function() return showHealth end, function(v) showHealth = v end, "health")
toggleRow(pages.visuals, 6, "Distance", "Distance next to the name", 56,
    function() return showDistance end, function(v) showDistance = v end, "distance")
toggleRow(pages.visuals, 7, "Tracers", "Lines from the screen to players", 56,
    function() return showTracers end, function(v) showTracers = v end, "tracers")

local originHint = label(pages.visuals, "Tracers start from", 11, THEME.sub)
originHint.Size = UDim2.new(1, 0, 0, 16)
originHint.LayoutOrder = 8
padding(originHint, 4, 0, 0, 0)

makeSegmented(pages.visuals, 9, {{"bottom", "Bottom"}, {"center", "Center"}, {"top", "Top"}},
    function() return tracerOrigin end, function(id) tracerOrigin = id end, "tracerOrigin")

sliderRow(pages.visuals, 10, "Line thickness", 1, 5, 1,
    function() return lineThickness end,
    function(v) return tf("%d px", v) end,
    function(v) lineThickness = v end, pages.visuals, "thickness")

sectionLabel(pages.visuals, "Who to show", 11)

makeSegmented(pages.visuals, 12, {{"all", "Everyone"}, {"enemies", "Enemies"}, {"allies", "Allies"}},
    function() return espFilter end, function(id) espFilter = id end, "espFilter")

local filterHint = label(pages.visuals, "Teams come from the game; mark allies manually on the Players tab.", 10, THEME.sub)
filterHint.Size = UDim2.new(1, 0, 0, 28)
filterHint.LayoutOrder = 13
filterHint.TextWrapped = true
filterHint.TextTruncate = Enum.TextTruncate.None
filterHint.TextYAlignment = Enum.TextYAlignment.Top
padding(filterHint, 4, 0, 4, 0)

sectionLabel(pages.visuals, "Radar", 14)

toggleRow(pages.visuals, 15, "Show radar", "Mini-map of players around you", 56,
    function() return radarEnabled end,
    function(v) radarEnabled = v end, "radar")

sliderRow(pages.visuals, 16, "Radar range", 50, 500, 25,
    function() return radarRange end,
    function(v) return tf("%d studs", v) end,
    function(v) radarRange = v end, pages.visuals, "radarRange")

sliderRow(pages.visuals, 17, "Radar size", 90, 220, 10,
    function() return radarSize end,
    function(v) return tf("%d px", v) end,
    function(v) radarSize = v end, pages.visuals, "radarSize")

sectionLabel(pages.visuals, "Limits", 18)

sliderRow(pages.visuals, 19, "Max distance", 100, 2000, 50,
    function() return maxDistValue end,
    function(v) return v >= 2000 and "∞" or (tf("%d studs", v)) end,
    function(v)
        maxDistValue = v
        maxDistance = (v >= 2000) and math.huge or v
    end, pages.visuals, "maxDist")

end -- ESP PAGE

--==================================================
-- COLORS PAGE
--==================================================
do -- COLORS PAGE

local currentMode = colorMode or "all"
local modeNames = {all = "All", enemies = "Enemies", teammates = "Teammates"}

local function availability()
    local hasEnemies, hasTeammates = false, false
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= me then
            if isTeammateOf(p) then
                hasTeammates = true
            else
                hasEnemies = true
            end
        end
    end
    return {all = true, enemies = hasEnemies, teammates = hasTeammates}
end

local function canApply()
    if not availability()[currentMode] then
        notify(tf("No matching players (%s)", tx(modeNames[currentMode])), THEME.warn)
        return false
    end
    return true
end

local function currentColor()
    if currentMode == "all" then
        return allColor
    elseif currentMode == "enemies" then
        return enemyColor
    end
    return teammateColor
end

local function applyColor(col)
    if currentMode == "all" then
        allColor = col
    elseif currentMode == "enemies" then
        enemyColor = col
    else
        teammateColor = col
    end
    colorMode = currentMode
    notify(tf("Color set: %s", tx(modeNames[currentMode])), col)
end

-- при сбросе настроек выбранный режим берётся из восстановленного состояния
Sync.add("reset", function()
    currentMode = colorMode or "all"
end)

makeSegmented(pages.colors, 1, {{"all", "All"}, {"enemies", "Enemies"}, {"teammates", "Teammates"}},
    function() return currentMode end,
    function(id)
        currentMode = id
        if not availability()[id] then
            notify(tf("No matching players (%s)", tx(modeNames[id])), THEME.warn)
        end
    end, "colorMode")

-- выбор режима должен обновлять подсветку в палитре
Sync.add("colorMode", function()
    Sync.run("colors")
end)

local modeHint = label(pages.colors, "Applies to the selected group. Auto uses team colors or name-tag colors.", 10, THEME.sub)
modeHint.Size = UDim2.new(1, 0, 0, 28)
modeHint.LayoutOrder = 2
modeHint.TextWrapped = true
modeHint.TextTruncate = Enum.TextTruncate.None
modeHint.TextYAlignment = Enum.TextYAlignment.Top
padding(modeHint, 4, 0, 4, 0)

sectionLabel(pages.colors, "Palette", 3)

paletteCard(pages.colors, 4, currentColor, applyColor, "colors", canApply)

local resetBtn = new("TextButton", {
    Name = "ResetColors",
    Text = "Reset colors (Auto)",
    Size = UDim2.new(1, 0, 0, 40),
    BackgroundColor3 = Color3.fromRGB(70, 44, 60),
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    LayoutOrder = 5,
    Parent = pages.colors,
})
round(resetBtn, 12)
hover(resetBtn, Color3.fromRGB(70, 44, 60), Color3.fromRGB(96, 56, 76))
pressable(resetBtn, 0.97)
resetBtn.Activated:Connect(function()
    colorMode = nil
    allColor = nil
    enemyColor = nil
    teammateColor = nil
    Sync.run("colors")
    notify("Colors reset to Auto", THEME.good)
end)

sectionLabel(pages.colors, "Rainbow", 6)

toggleRow(pages.colors, 7, "Rainbow ESP", "Smooth rainbow cycle (overrides chosen colors)", 56,
    function() return rainbowEnabled end,
    function(v)
        rainbowEnabled = v
        if v then updateRainbow(os.clock()) end
        notify(v and "Rainbow ESP enabled" or "Rainbow ESP disabled", v and currentRainbow or THEME.sub)
    end, "rainbow")

sliderRow(pages.colors, 8, "Rainbow speed", 1, 10, 1,
    function() return rainbowSpeed end,
    function(v) return tostring(v) .. "x" end,
    function(v) rainbowSpeed = v end, pages.colors, "rainbowSpeed")

end -- COLORS PAGE


--==================================================
-- PLAYERS PAGE
--==================================================
do -- PLAYERS PAGE

local playerSort = "dist"  -- dist | name | health
local playerShow = "all"   -- all | allies | hidden

local searchCard = makeCard(pages.players, 1, 46)

local searchBox = new("TextBox", {
    Name = "Search",
    Size = UDim2.new(1, -28, 1, -12),
    Position = UDim2.fromOffset(14, 6),
    BackgroundTransparency = 1,
    Text = "",
    PlaceholderText = "Search player...",
    PlaceholderColor3 = THEME.sub,
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamMedium,
    TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
    Parent = searchCard,
})

local emptyLabel = label(pages.players, "No other players on the server", 12, THEME.sub, Enum.Font.GothamMedium, Enum.TextXAlignment.Center)
emptyLabel.Size = UDim2.new(1, 0, 0, 40)
emptyLabel.LayoutOrder = 99999
emptyLabel.Visible = false

local playerRows = {}
local ALLY_ON = Color3.fromRGB(60, 160, 95)

local function paintPill(btn, active, onColor)
    tween(btn, {
        BackgroundColor3 = active and onColor or THEME.cardHover,
        TextColor3 = active and Color3.new(1, 1, 1) or THEME.sub,
    }, 0.12)
end

-- Поиск по нику / имени + фильтр «All / Allies / Hidden»
local function applyFilters()
    local q = string.lower(searchBox.Text or "")
    local shown = 0

    for p, r in pairs(playerRows) do
        local match = q == ""
            or string.find(string.lower(p.Name), q, 1, true) ~= nil
            or string.find(string.lower(p.DisplayName), q, 1, true) ~= nil

        if match then
            if playerShow == "allies" then
                match = (manualAllies[p] or isTeammateOf(p)) and true or false
            elseif playerShow == "hidden" then
                match = ignoredPlayers[p] == true
            end
        end

        r.row.Visible = match
        if match then shown += 1 end
    end

    emptyLabel.Visible = (shown == 0)
    setText(emptyLabel, (next(playerRows) == nil) and "No other players on the server" or "Nothing found")
end

local function repaintRows()
    for p, r in pairs(playerRows) do
        paintPill(r.allyBtn, manualAllies[p], ALLY_ON)
        paintPill(r.hideBtn, ignoredPlayers[p], THEME.bad)
    end
    applyFilters()
end

Sync.add("players", repaintRows)

makeSegmented(pages.players, 2, {{"dist", "Distance"}, {"name", "Name"}, {"health", "Health"}},
    function() return playerSort end,
    function(id)
        playerSort = id
        if refreshPlayers then refreshPlayers() end
    end, "playerSort")

makeSegmented(pages.players, 3, {{"all", "All"}, {"allies", "Allies"}, {"hidden", "Hidden"}},
    function() return playerShow end,
    function(id)
        playerShow = id
        applyFilters()
    end, "playerShow")

-- Массовые действия
local bulkRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundTransparency = 1,
    LayoutOrder = 4,
    Parent = pages.players,
})
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 8),
    Parent = bulkRow,
})

local function bulkButton(text, order, onClick)
    local b = pillButton(bulkRow, text, UDim2.new(1 / 3, -6, 1, 0))
    b.LayoutOrder = order
    b.Activated:Connect(onClick)
end

bulkButton("Hide all", 1, function()
    for p in pairs(playerRows) do
        ignoredPlayers[p] = true
    end
    repaintRows()
    notify("All players hidden", THEME.warn)
end)

bulkButton("Show all", 2, function()
    for p in pairs(ignoredPlayers) do
        ignoredPlayers[p] = nil
    end
    repaintRows()
    notify("All players visible again", THEME.good)
end)

bulkButton("Clear allies", 3, function()
    for p in pairs(manualAllies) do
        manualAllies[p] = nil
    end
    repaintRows()
    notify("Allies cleared", THEME.accent)
end)

local function addPlayerRow(p)
    if p == me or playerRows[p] then return end

    local row = new("Frame", {
        Name = "P_" .. p.Name,
        Size = UDim2.new(1, 0, 0, 58),
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
        LayoutOrder = 1000,
        Parent = pages.players,
    })
    round(row, 12)
    addStroke(row, THEME.stroke, 1, 0.4)

    local dot = new("Frame", {
        Size = UDim2.fromOffset(12, 12),
        Position = UDim2.fromOffset(14, 23),
        BackgroundColor3 = THEME.off,
        BorderSizePixel = 0,
        Parent = row,
    })
    round(dot, 6)

    local nameL = label(row, "", 13, THEME.text, Enum.Font.GothamBold)
    nameL.Text = p.DisplayName
    nameL:SetAttribute("NoI18n", true)
    nameL.Size = UDim2.new(1, -188, 0, 18)
    nameL.Position = UDim2.fromOffset(36, 11)

    local subL = label(row, "", 10, THEME.sub)
    subL.Text = "@" .. p.Name
    subL:SetAttribute("NoI18n", true)
    subL.Size = UDim2.new(1, -188, 0, 14)
    subL.Position = UDim2.fromOffset(36, 31)

    local allyBtn = pillButton(row, "Ally", UDim2.fromOffset(60, 32))
    allyBtn.AnchorPoint = Vector2.new(1, 0.5)
    allyBtn.Position = UDim2.new(1, -78, 0.5, 0)

    local hideBtn = pillButton(row, "Hide", UDim2.fromOffset(60, 32))
    hideBtn.AnchorPoint = Vector2.new(1, 0.5)
    hideBtn.Position = UDim2.new(1, -10, 0.5, 0)

    paintPill(allyBtn, manualAllies[p], ALLY_ON)
    paintPill(hideBtn, ignoredPlayers[p], THEME.bad)

    allyBtn.Activated:Connect(function()
        manualAllies[p] = (not manualAllies[p]) or nil
        paintPill(allyBtn, manualAllies[p], ALLY_ON)
        notify(tf(manualAllies[p] and "%s is now an ally" or "%s removed from allies", p.DisplayName), THEME.good)
        applyFilters()
    end)

    hideBtn.Activated:Connect(function()
        ignoredPlayers[p] = (not ignoredPlayers[p]) or nil
        paintPill(hideBtn, ignoredPlayers[p], THEME.bad)
        notify(tf(ignoredPlayers[p] and "%s hidden" or "%s visible again", p.DisplayName), THEME.warn)
        applyFilters()
    end)

    playerRows[p] = {row = row, dot = dot, sub = subL, allyBtn = allyBtn, hideBtn = hideBtn, dist = 1e9, hp = 1e9}
    applyFilters()
end

local function removePlayerRow(p)
    local r = playerRows[p]
    if r then
        r.row:Destroy()
        playerRows[p] = nil
    end
    manualAllies[p] = nil
    ignoredPlayers[p] = nil
    applyFilters()
end

-- Обновляет расстояние / здоровье / цвет и расставляет строки по выбранной сортировке
refreshPlayers = function()
    local camera = workspace.CurrentCamera
    local camPos = camera and camera.CFrame.Position

    for p, r in pairs(playerRows) do
        local dist
        local character = p.Character
        local part = character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head"))
        if camPos and part and part:IsA("BasePart") then
            dist = (part.Position - camPos).Magnitude
        end

        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local hp = humanoid and math.floor(humanoid.Health + 0.5)

        r.dist = dist or 1e9
        r.hp = hp or 1e9

        local text = "@" .. p.Name
        if dist then text = text .. "  ·  " .. tf("%d studs", math.floor(dist)) end
        if hp then text = text .. "  ·  " .. hp .. " HP" end
        r.sub.Text = text

        if playerColorProvider then
            local ok, col = pcall(playerColorProvider, p)
            if ok and typeof(col) == "Color3" then
                r.dot.BackgroundColor3 = col
            end
        end
    end

    local list = {}
    for p in pairs(playerRows) do
        list[#list + 1] = p
    end
    table.sort(list, function(a, b)
        local ra, rb = playerRows[a], playerRows[b]
        if playerSort == "name" then
            return string.lower(a.DisplayName) < string.lower(b.DisplayName)
        elseif playerSort == "health" and ra.hp ~= rb.hp then
            return ra.hp < rb.hp
        end
        return ra.dist < rb.dist
    end)
    for i, p in ipairs(list) do
        playerRows[p].row.LayoutOrder = 10 + i
    end

    applyFilters()
end

searchBox:GetPropertyChangedSignal("Text"):Connect(applyFilters)

for _, p in ipairs(Players:GetPlayers()) do
    addPlayerRow(p)
end
table.insert(connections, Players.PlayerAdded:Connect(addPlayerRow))
table.insert(connections, Players.PlayerRemoving:Connect(removePlayerRow))
applyFilters()

end -- PLAYERS PAGE

--==================================================
-- BOTS PAGE (ESP для ботов / NPC)
--==================================================
do -- BOTS PAGE

-- Поле ввода (для фильтров)
local function makeInput(parent, order, titleText, placeholder, getter, setter, key)
    local k = key or ("input_" .. tostring(order))
    local card = makeCard(parent, order, 68)

    local t = label(card, titleText, 11, THEME.sub, Enum.Font.GothamBold)
    t.Size = UDim2.new(1, -28, 0, 14)
    t.Position = UDim2.fromOffset(14, 8)

    local box = new("TextBox", {
        Size = UDim2.new(1, -28, 0, 30),
        Position = UDim2.fromOffset(14, 28),
        BackgroundColor3 = THEME.bg,
        Text = getter() or "",
        PlaceholderText = placeholder,
        PlaceholderColor3 = THEME.sub,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        BorderSizePixel = 0,
        Parent = card,
    })
    round(box, 9)
    padding(box, 10, 0, 10, 0)

    box.FocusLost:Connect(function()
        setter(box.Text)
        Sync.run(k)
    end)

    Sync.add(k, function()
        box.Text = getter() or ""
    end)
    return box
end

local function parseList(str)
    local list = {}
    for token in string.gmatch(str or "", "[^,]+") do
        token = string.lower((string.gsub(token, "^%s*(.-)%s*$", "%1")))
        if token ~= "" then
            list[#list + 1] = token
        end
    end
    return list
end

toggleRow(pages.bots, 1, "Bot ESP", "Track characters with a Humanoid that are not players", 56,
    function() return bot.enabled end,
    function(v)
        bot.enabled = v
        notify(v and "Bot ESP enabled" or "Bot ESP disabled", v and THEME.good or THEME.sub)
    end, "botEnabled")

local foundCard = makeCard(pages.bots, 2, 46)
local foundCap = label(foundCard, "Bots found", 12, THEME.sub, Enum.Font.GothamBold)
foundCap.Size = UDim2.new(0.6, -14, 1, 0)
foundCap.Position = UDim2.fromOffset(14, 0)
stat.bots = label(foundCard, "0", 18, THEME.text, Enum.Font.GothamBlack, Enum.TextXAlignment.Right)
stat.bots.Size = UDim2.new(0.4, -14, 1, 0)
stat.bots.Position = UDim2.new(0.6, 0, 0, 0)

sectionLabel(pages.bots, "Color", 3)

paletteCard(pages.bots, 4,
    function() return bot.color end,
    function(c) bot.color = c end, "botColor")

toggleRow(pages.bots, 5, "Rainbow", "Smooth rainbow cycle for bots", 56,
    function() return bot.rainbow end,
    function(v)
        bot.rainbow = v
        if v then updateRainbow(os.clock()) end
    end, "botRainbow")

local defaultColorBtn = pillButton(pages.bots, "Default color (orange)", UDim2.new(1, 0, 0, 38))
defaultColorBtn.LayoutOrder = 6
defaultColorBtn.Activated:Connect(function()
    bot.color = nil
    Sync.run("botColor")
    notify("Bot color reset to default", THEME.good)
end)

sectionLabel(pages.bots, "Display", 7)

toggleRow(pages.bots, 8, "Names", nil, 46, function() return bot.names end, function(v) bot.names = v end, "botNames")
toggleRow(pages.bots, 9, "Heads", nil, 46, function() return bot.heads end, function(v) bot.heads = v end, "botHeads")
toggleRow(pages.bots, 10, "Lines", nil, 46, function() return bot.lines end, function(v) bot.lines = v end, "botLines")
toggleRow(pages.bots, 11, "Health bar", nil, 46, function() return bot.health end, function(v) bot.health = v end, "botHealth")
toggleRow(pages.bots, 12, "Distance", nil, 46, function() return bot.distance end, function(v) bot.distance = v end, "botDistance")
toggleRow(pages.bots, 13, "Tracers", nil, 46, function() return bot.tracers end, function(v) bot.tracers = v end, "botTracers")
toggleRow(pages.bots, 14, "Show on radar", "Bots appear on the Home radar", 56,
    function() return bot.radar end, function(v) bot.radar = v end, "botRadar")

sectionLabel(pages.bots, "Limits", 15)

sliderRow(pages.bots, 16, "Max distance", 100, 2000, 50,
    function() return bot.maxDistValue end,
    function(v) return v >= 2000 and "∞" or (tf("%d studs", v)) end,
    function(v)
        bot.maxDistValue = v
        bot.maxDist = (v >= 2000) and math.huge or v
    end, pages.bots, "botMaxDist")

sliderRow(pages.bots, 17, "Max bots drawn", 10, 500, 10,
    function() return bot.limit end,
    function(v) return tostring(v) end,
    function(v) bot.limit = v end, pages.bots, "botLimit")

sectionLabel(pages.bots, "Filters", 18)

makeInput(pages.bots, 19, "Only names containing", "e.g. zombie, boss",
    function() return bot.include end,
    function(text)
        bot.include = text
        bot.includeList = parseList(text)
        bot.fver += 1
    end, "botInclude")

makeInput(pages.bots, 20, "Ignore names containing", "e.g. dummy, shop",
    function() return bot.exclude end,
    function(text)
        bot.exclude = text
        bot.excludeList = parseList(text)
        bot.fver += 1
    end, "botExclude")

local filterNote = label(pages.bots, "Separate words with commas. Leave empty to show every bot.", 10, THEME.sub)
filterNote.Size = UDim2.new(1, 0, 0, 28)
filterNote.LayoutOrder = 21
filterNote.TextWrapped = true
filterNote.TextTruncate = Enum.TextTruncate.None
filterNote.TextYAlignment = Enum.TextYAlignment.Top
padding(filterNote, 4, 0, 4, 0)

end -- BOTS PAGE


--==================================================
-- LAUNCHER PAGE
--==================================================
do -- LAUNCHER PAGE

local MODE_INFO = {
    ball = "Floating button: tap it to open the menu. Drag it anywhere.",
    bar = "White bar at the bottom of the screen: tap it or swipe up to open the menu.",
    key = "Open the menu with a key or a key combination (keyboard required).",
}
local MODE_NAMES = {ball = "Ball", bar = "Bar", key = "Key"}

local groups = {}
local refreshModeUI
local infoLabel

makeSegmented(pages.launcher, 1, {{"ball", "Ball"}, {"bar", "Bar"}, {"key", "Key"}},
    function() return launcherMode end,
    function(id)
        launcherMode = id
        refreshModeUI()
        if id == "key" and not UserInputService.KeyboardEnabled then
            notify("This mode needs a keyboard", THEME.warn)
        else
            notify(tf("Mode: %s — minimize the menu with “–”", tx(MODE_NAMES[id])), THEME.accent)
        end
    end, "launchMode")

infoLabel = label(pages.launcher, MODE_INFO[launcherMode], 11, THEME.sub)
infoLabel.Size = UDim2.new(1, 0, 0, 34)
infoLabel.LayoutOrder = 2
infoLabel.TextWrapped = true
infoLabel.TextTruncate = Enum.TextTruncate.None
infoLabel.TextYAlignment = Enum.TextYAlignment.Top
padding(infoLabel, 4, 0, 4, 0)

local function makeGroup(id)
    local g = new("Frame", {
        Name = "Group_" .. id,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 3,
        Visible = false,
        Parent = pages.launcher,
    })
    new("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        Parent = g,
    })
    groups[id] = g
    return g
end

local groupBall = makeGroup("ball")
local groupBar = makeGroup("bar")
local groupKey = makeGroup("key")

refreshModeUI = function()
    for id, g in pairs(groups) do
        g.Visible = (launcherMode == id)
    end
    setText(infoLabel, MODE_INFO[launcherMode])
    refreshLauncher()
end
Sync.add("launchMode", refreshModeUI)

----------------------------------------------------------
-- BALL
----------------------------------------------------------
do
    local pvCard = makeCard(groupBall, 1, 104)
    local pvBg = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(56, 56),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Parent = pvCard,
    })
    local pvCorner = new("UICorner", {CornerRadius = UDim.new(0.5, 0), Parent = pvBg})
    accentGradient(pvBg, 45)
    local pvStroke = addStroke(pvBg, Color3.new(1, 1, 1), 2, 0.55)
    local pvText = label(pvBg, "K", 28, Color3.new(1, 1, 1), Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
    pvText.Size = UDim2.fromScale(1, 1)
    pvText.TextTruncate = Enum.TextTruncate.None

    local function refreshBallStyle()
        ball.Size = UDim2.fromOffset(ballSize, ballSize)
        applyBallStyle(ballCorner, ballText, ballSize, ballShape, twMark, ballStroke)

        local pv = math.min(ballSize, 72)
        pvBg.Size = UDim2.fromOffset(pv, pv)
        applyBallStyle(pvCorner, pvText, pv, ballShape, twMark, pvStroke)

        clampToScreen(ball, Vector2.new(ballSize, ballSize))
    end
    Sync.add("ballShape", refreshBallStyle)
    Sync.add("ballSize", refreshBallStyle)
    Sync.add("twMark", refreshBallStyle)

    makeSegmented(groupBall, 2, {{"circle", "Circle"}, {"rounded", "Rounded"}, {"square", "Square"}},
        function() return ballShape end, function(id) ballShape = id end, "ballShape")

    sliderRow(groupBall, 3, "Button size", 40, 90, 2,
        function() return ballSize end,
        function(v) return tf("%d px", v) end,
        function(v) ballSize = v end, pages.launcher, "ballSize")

    toggleRow(groupBall, 4, "TW mark", "ToxicWar mark in the center of the button", 56,
        function() return twMark end,
        function(v)
            twMark = v
            notify(v and "TW mark enabled — by ToxicWar" or "TW mark disabled", THEME.accent)
        end, "twMark")

    refreshBallStyle()
end

----------------------------------------------------------
-- BAR
----------------------------------------------------------
do
    local barCard = makeCard(groupBar, 1, 108)
    local mock = new("Frame", {
        Size = UDim2.new(1, -28, 0, 64),
        Position = UDim2.fromOffset(14, 12),
        BackgroundColor3 = THEME.bg,
        BorderSizePixel = 0,
        Parent = barCard,
    })
    round(mock, 10)
    addStroke(mock, THEME.stroke, 1, 0.3)
    local mockPill = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -7),
        Size = UDim2.fromOffset(84, 5),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Parent = mock,
    })
    round(mockPill, 3)
    local mockLabel = label(barCard, "This is how the bar looks at the bottom of the screen", 10, THEME.sub, Enum.Font.Gotham, Enum.TextXAlignment.Center)
    mockLabel.Size = UDim2.new(1, 0, 0, 16)
    mockLabel.Position = UDim2.fromOffset(0, 84)
end

----------------------------------------------------------
-- KEY
----------------------------------------------------------
do
    local KEY_SHORT = {
        LeftControl = "Ctrl", RightControl = "RCtrl",
        LeftShift = "Shift", RightShift = "RShift",
        LeftAlt = "Alt", RightAlt = "RAlt",
    }

    local function comboText(list)
        local parts = {}
        for i, kc in ipairs(list) do
            parts[i] = KEY_SHORT[kc.Name] or kc.Name
        end
        return table.concat(parts, " + ")
    end

    local keyCard = makeCard(groupKey, 1, 68)
    do
        local keyTitle = label(keyCard, "Hotkey", 13, THEME.text, Enum.Font.GothamBold)
        keyTitle.Size = UDim2.new(1, -190, 0, 18)
        keyTitle.Position = UDim2.fromOffset(14, 16)
        local keySub = label(keyCard, "Tap the button, then press keys", 10, THEME.sub)
        keySub.Size = UDim2.new(1, -190, 0, 14)
        keySub.Position = UDim2.fromOffset(14, 36)
    end

    local capBtn = new("TextButton", {
        Name = "CaptureBtn",
        Size = UDim2.fromOffset(160, 40),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        BackgroundColor3 = THEME.cardHover,
        Text = "",
        TextColor3 = THEME.accent,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Parent = keyCard,
    })
    round(capBtn, 11)
    pressable(capBtn, 0.94)
    local capStroke = addStroke(capBtn, THEME.stroke, 1, 0.3)

    do
        local hintCard = makeCard(groupKey, 2, 58)
        local hintLabel = label(hintCard, "Combination: hold 2–3 keys at once (for example Ctrl + M), then release. Esc cancels.", 11, THEME.sub)
        hintLabel.Size = UDim2.new(1, -28, 1, -16)
        hintLabel.Position = UDim2.fromOffset(14, 8)
        hintLabel.TextWrapped = true
        hintLabel.TextTruncate = Enum.TextTruncate.None
        hintLabel.TextYAlignment = Enum.TextYAlignment.Center
    end

    local capturing = false
    local captured = {}
    local downKeys = {}

    local function updateComboButton()
        if capturing then
            capBtn.Text = (#captured > 0) and (comboText(captured) .. " + …") or tx("Press keys…")
            capBtn.TextColor3 = THEME.warn
            capStroke.Color = THEME.warn
        else
            capBtn.Text = comboText(keyCombo)
            capBtn.TextColor3 = THEME.accent
            capStroke.Color = THEME.stroke
        end
    end

    onAccent(function()
        if not capturing then
            capBtn.TextColor3 = THEME.accent
        end
    end)
    L.watch(updateComboButton)
    Sync.add("hotkey", updateComboButton)

    capBtn.Activated:Connect(function()
        if capturing then
            capturing = false
            captured = {}
            downKeys = {}
            updateComboButton()
            return
        end
        capturing = true
        captured = {}
        downKeys = {}
        updateComboButton()
        notify("Press a key or a combination", THEME.accent)
    end)

    table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
        if not alive then return end
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        local kc = input.KeyCode

        if capturing then
            if kc ~= Enum.KeyCode.Unknown then
                downKeys[kc] = true
                if not table.find(captured, kc) and #captured < 3 then
                    table.insert(captured, kc)
                end
                updateComboButton()
            end
            return
        end

        if processed then return end

        if launcherMode == "key" then
            if table.find(keyCombo, kc) then
                local all = true
                for _, k in ipairs(keyCombo) do
                    if not UserInputService:IsKeyDown(k) then
                        all = false
                        break
                    end
                end
                if all then
                    toggleMenu()
                end
            end
        elseif kc == Enum.KeyCode.RightShift then
            -- аварийное открытие/скрытие во всех режимах, кроме "Key"
            toggleMenu()
        end
    end))

    table.insert(connections, UserInputService.InputEnded:Connect(function(input)
        if not capturing or input.UserInputType ~= Enum.UserInputType.Keyboard then return end

        downKeys[input.KeyCode] = nil
        if next(downKeys) == nil and #captured > 0 then
            capturing = false
            if #captured == 1 and captured[1] == Enum.KeyCode.Escape then
                notify("Cancelled", THEME.sub)
            else
                keyCombo = captured
                notify(tf("Hotkey: %s", comboText(keyCombo)), THEME.good)
            end
            captured = {}
            updateComboButton()
        end
    end))

    updateComboButton()
end

refreshModeUI()

end -- LAUNCHER PAGE

--==================================================
-- SETTINGS PAGE
--==================================================
do -- SETTINGS PAGE

local function openTelegram()
    local link = "https://t.me/GG_GoreBox"
    local copied = false

    pcall(function()
        if setclipboard then
            setclipboard(link)
            copied = true
        elseif toclipboard then
            toclipboard(link)
            copied = true
        end
    end)

    pcall(function()
        GuiService:OpenBrowserWindow(link)
    end)

    if copied then
        notify(tf("Link copied: %s", "t.me/GG_GoreBox"), THEME.accent2)
    else
        notify("t.me/GG_GoreBox", THEME.accent2)
    end
end

-- ---------- Theme ----------
sectionLabel(pages.settings, "Theme", 1)

local themeCard = new("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundColor3 = THEME.card,
    BorderSizePixel = 0,
    LayoutOrder = 2,
    Parent = pages.settings,
})
round(themeCard, 12)
addStroke(themeCard, THEME.stroke, 1, 0.4)
padding(themeCard, 12, 12, 12, 12)
new("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 10),
    Parent = themeCard,
})

local themeGrid = new("Frame", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    LayoutOrder = 1,
    Parent = themeCard,
})
new("UIGridLayout", {
    CellSize = UDim2.fromOffset(40, 40),
    CellPadding = UDim2.fromOffset(12, 10),
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = themeGrid,
})

local themeNameLabel = label(themeCard, "", 12, THEME.sub, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
themeNameLabel.Size = UDim2.new(1, 0, 0, 16)
themeNameLabel.LayoutOrder = 2

local themeChips = {}

-- Подсветка выбранной темы всегда строится от accentIndex (единственный источник истины)
local function refreshChips(instant)
    for k, s in ipairs(themeChips) do
        local t = (k == accentIndex) and 0 or 1
        if instant then
            s.Transparency = t
        else
            tween(s, {Transparency = t}, 0.18)
        end
    end
    themeNameLabel.Text = tx(ACCENTS[accentIndex].name)
end

local themeBusy = false

-- Смена темы с плавным переходом (одинаково для всех тем)
local function pickTheme(i)
    if i == accentIndex then return end
    local p = ACCENTS[i]

    accentIndex = i -- состояние обновляем сразу: подсветка не отстаёт от реальной темы
    refreshChips()
    notify(tf("Theme: %s", tx(p.name)), p.a)

    if themeBusy then
        applyAccent(i)
        return
    end
    themeBusy = true

    task.spawn(function()
        veil.Visible = true
        veil.Active = true
        veil.BackgroundTransparency = 1
        tween(veil, {BackgroundTransparency = 0.35}, 0.14, Enum.EasingStyle.Sine)
        task.wait(0.16)
        if not alive then return end

        applyAccent(accentIndex)

        tween(veil, {BackgroundTransparency = 1}, 0.45, Enum.EasingStyle.Sine)
        task.wait(0.47)
        if not alive then return end

        veil.Visible = false
        veil.Active = false
        themeBusy = false
    end)
end

for i, p in ipairs(ACCENTS) do
    local chip = new("TextButton", {
        Name = "Theme_" .. p.name,
        Text = "",
        Size = UDim2.fromOffset(40, 40),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        LayoutOrder = i,
        Parent = themeGrid,
    })
    round(chip, 20)
    new("UIGradient", {
        Color = ColorSequence.new(p.a, p.b),
        Rotation = 45,
        Parent = chip,
    })
    themeChips[i] = addStroke(chip, Color3.new(1, 1, 1), 2.5, 1)
    pressable(chip, 0.86)
    chip.Activated:Connect(function()
        pickTheme(i)
    end)
end
refreshChips(true)
L.watch(function()
    refreshChips(true)
end)

Sync.add("theme", function()
    applyAccent(accentIndex)
    refreshChips(true)
end)

-- ---------- Language ----------
sectionLabel(pages.settings, "Language", 3)

makeSegmented(pages.settings, 4, {{"en", "English"}, {"ru", "Русский"}},
    function() return lang end,
    function(id)
        lang = id
        L.refresh()
    end, "lang")

Sync.add("lang", function()
    L.refresh()
end)

-- ---------- Interface ----------
sectionLabel(pages.settings, "Interface", 5)

sliderRow(pages.settings, 6, "UI size", 70, 130, 5,
    function() return math.floor(userScale * 100 + 0.5) end,
    function(v) return tostring(v) .. "%" end,
    function(v)
        userScale = v / 100
        if applyLayout then applyLayout() end
    end, pages.settings, "scale")

Sync.add("scale", function()
    if applyLayout then applyLayout() end
end)

-- ---------- Detection path ----------
sectionLabel(pages.settings, "Detection path", 7)

local paths = {
    {id = "auto", name = "Auto (Recommended)", desc = "Tries every method"},
    {id = "standard", name = "Standard Rigs", desc = "R15 / R6 only"},
    {id = "custom", name = "Custom Parts", desc = "Searches all descendants"},
    {id = "nameonly", name = "Name Tags Only", desc = "Colors from name tags only"},
}

local pathRows = {}

refreshPaths = function()
    for id, entry in pairs(pathRows) do
        local active = (espPath == id)
        tween(entry.row, {BackgroundColor3 = active and THEME.accentDim or THEME.card}, 0.15)
        tween(entry.stroke, {
            Color = active and THEME.accent or THEME.stroke,
            Transparency = active and 0.1 or 0.4,
        }, 0.15)
        tween(entry.dot, {BackgroundTransparency = active and 0 or 1}, 0.15)
        entry.dot.BackgroundColor3 = THEME.accent
    end
end

for i, p in ipairs(paths) do
    local row = new("TextButton", {
        Name = "Path_" .. p.id,
        Size = UDim2.new(1, 0, 0, 54),
        BackgroundColor3 = THEME.card,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        LayoutOrder = 8 + i,
        Parent = pages.settings,
    })
    round(row, 12)
    local st = addStroke(row, THEME.stroke, 1, 0.4)
    pressable(row, 0.985)

    local t = label(row, p.name, 13, THEME.text, Enum.Font.GothamBold)
    t.Size = UDim2.new(1, -56, 0, 18)
    t.Position = UDim2.fromOffset(14, 10)

    local d = label(row, p.desc, 10, THEME.sub)
    d.Size = UDim2.new(1, -56, 0, 14)
    d.Position = UDim2.fromOffset(14, 30)

    local radio = new("Frame", {
        Size = UDim2.fromOffset(20, 20),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = row,
    })
    round(radio, 10)
    addStroke(radio, THEME.sub, 1.5, 0.2)
    local dot = new("Frame", {
        Size = UDim2.fromOffset(10, 10),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        BackgroundColor3 = THEME.accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = radio,
    })
    round(dot, 5)

    pathRows[p.id] = {row = row, stroke = st, dot = dot}

    row.MouseEnter:Connect(function()
        if espPath ~= p.id then
            tween(row, {BackgroundColor3 = THEME.cardHover}, 0.12)
        end
    end)
    row.MouseLeave:Connect(function()
        if espPath ~= p.id then
            tween(row, {BackgroundColor3 = THEME.card}, 0.12)
        end
    end)

    row.Activated:Connect(function()
        espPath = p.id
        refreshPaths()
        notify(tf("Path: %s", tx(p.name)), THEME.accent)
    end)
end

onAccent(refreshPaths)
Sync.add("path", refreshPaths)

-- ---------- Storage ----------
sectionLabel(pages.settings, "Storage", 14)

local canSave = (writefile ~= nil) and (readfile ~= nil)
toggleRow(pages.settings, 15, "Auto-save",
    canSave and "Save settings between launches" or "Not available in this executor", 56,
    function() return autoSave and canSave end,
    function(v)
        autoSave = v and canSave
        if canSave then
            saveSettingsNow(true)
            notify(autoSave and "Auto-save enabled" or "Auto-save disabled", THEME.accent)
        else
            notify("This executor cannot save files", THEME.warn)
        end
    end, "autoSave")

-- Реальный сброс: возвращает ВСЕ настройки к значениям по умолчанию (двойное нажатие)
local resetBtn = new("TextButton", {
    Name = "ResetAll",
    Text = "Reset all settings",
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundColor3 = Color3.fromRGB(70, 44, 60),
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    LayoutOrder = 16,
    Parent = pages.settings,
})
round(resetBtn, 12)
hover(resetBtn, Color3.fromRGB(70, 44, 60), Color3.fromRGB(96, 56, 76))
pressable(resetBtn, 0.97)

local resetArmed = false
resetBtn.Activated:Connect(function()
    if not resetArmed then
        resetArmed = true
        setText(resetBtn, "Tap again to confirm")
        task.delay(3, function()
            if resetArmed then
                resetArmed = false
                setText(resetBtn, "Reset all settings")
            end
        end)
        return
    end

    resetArmed = false
    setText(resetBtn, "Reset all settings")
    resetAllSettings()
    saveSettingsNow(true)
    notify("All settings were reset to defaults", THEME.good)
end)

-- ---------- About ----------
sectionLabel(pages.settings, "About", 20)

local aboutCard = makeCard(pages.settings, 21, 96)
local aboutTitle = label(aboutCard, "", 13, THEME.text, Enum.Font.GothamBold)
local function setAboutTitle()
    aboutTitle.Text = "Kek " .. tx("Skeleton Visualizer") .. " " .. VERSION
end
setAboutTitle()
L.watch(setAboutTitle)
aboutTitle.Size = UDim2.new(1, -28, 0, 18)
aboutTitle.Position = UDim2.fromOffset(14, 12)
local aboutSub = label(aboutCard, "by ToxicWar", 11, THEME.sub)
aboutSub.Size = UDim2.new(1, -28, 0, 16)
aboutSub.Position = UDim2.fromOffset(14, 34)
local aboutBtn = new("TextButton", {
    Text = "Telegram",
    Size = UDim2.new(1, -28, 0, 32),
    Position = UDim2.fromOffset(14, 56),
    BackgroundColor3 = Color3.fromRGB(34, 110, 165),
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 12,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Parent = aboutCard,
})
round(aboutBtn, 10)
hover(aboutBtn, Color3.fromRGB(34, 110, 165), Color3.fromRGB(48, 132, 192))
pressable(aboutBtn, 0.97)
aboutBtn.Activated:Connect(openTelegram)
telegramRailBtn.Activated:Connect(openTelegram)

end -- SETTINGS PAGE

end -- widgets + pages


--==================================================
-- ADAPTIVE LAYOUT (ПК / планшет / телефон, ландшафт / портрет)
--==================================================

applyLayout = function()
    local vp = getViewport()
    local landscape = vp.X >= vp.Y * 1.05
    local base = landscape and LAND or PORT
    currentBase = base

    menu.Size = UDim2.fromOffset(base.W, base.H)

    local fit = math.min((vp.X - 16) / base.W, (vp.Y - 16) / base.H)
    local s = math.clamp(fit, 0.45, 1.25) * userScale
    s = math.min(s, fit)
    s = math.max(s, 0.4)
    uiScale.Scale = s
    uiScale:SetAttribute("Base", s)

    if landscape then
        rail.Visible = true
        dock.Visible = false
        rail.Position = UDim2.fromOffset(8, 56)
        rail.Size = UDim2.fromOffset(152, base.H - 64)
        pagesHolder.Position = UDim2.fromOffset(170, 56)
        pagesHolder.Size = UDim2.fromOffset(base.W - 170 - 10, base.H - 64)
    else
        rail.Visible = false
        dock.Visible = true
        dock.Position = UDim2.fromOffset(8, base.H - 70)
        dock.Size = UDim2.fromOffset(base.W - 16, 62)
        pagesHolder.Position = UDim2.fromOffset(10, 56)
        pagesHolder.Size = UDim2.fromOffset(base.W - 20, base.H - 56 - 78)
    end

    clampToScreen(menu, Vector2.new(base.W, base.H) * s)
    clampToScreen(ball, Vector2.new(ballSize, ballSize))
end

--==================================================
-- DRAG MENU / LAUNCHER
--==================================================

makeDraggable(menu, header, function()
    return Vector2.new(currentBase.W, currentBase.H) * uiScale.Scale
end)

local ballDrag = makeDraggable(ball, ball, function()
    return Vector2.new(ballSize, ballSize)
end)

minimize.Activated:Connect(function()
    setMenuOpen(false)
end)

ball.Activated:Connect(function()
    if ballDrag.moved then return end
    setMenuOpen(true)
end)

launcherBar.Activated:Connect(function()
    setMenuOpen(true)
end)

-- Перестраиваем раскладку при смене размера экрана / поворота
local viewportConnection
local function bindViewport()
    if viewportConnection then
        viewportConnection:Disconnect()
        viewportConnection = nil
    end
    local cam = workspace.CurrentCamera
    if cam then
        viewportConnection = cam:GetPropertyChangedSignal("ViewportSize"):Connect(applyLayout)
    end
end
bindViewport()
table.insert(connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    bindViewport()
    applyLayout()
end))
table.insert(connections, {
    Disconnect = function()
        if viewportConnection then
            viewportConnection:Disconnect()
            viewportConnection = nil
        end
    end
})

--==================================================
-- LIVE UPDATES (FPS / Ping / статистика / список игроков)
--==================================================

local fpsFrames = 0
local fpsElapsed = 0
local performanceClock = 0
local rainbowPreviewClock = 0
local graphClock = 0
local lastFps = 0
local lastPing

local function readPing()
    local ok, value = pcall(function()
        local item = Stats.Network.ServerStatsItem:FindFirstChild("Data Ping")
        if not item then
            return nil
        end

        local numberValue = item:GetValue()
        if typeof(numberValue) == "number" then
            return numberValue
        end

        local textValue = item:GetValueString()
        return tonumber(string.match(textValue, "[%d%.]+"))
    end)

    if ok and typeof(value) == "number" then
        return math.floor(value + 0.5)
    end
    return nil
end

local performanceConnection = RunService.RenderStepped:Connect(function(deltaTime)
    if not alive or not gui.Parent then
        return
    end

    -- Пока меню скрыто — ничего не считаем
    if not menu.Visible then
        fpsFrames = 0
        fpsElapsed = 0
        performanceClock = 0
        graphClock = 0
        return
    end

    fpsFrames += 1
    fpsElapsed += deltaTime
    performanceClock += deltaTime
    graphClock += deltaTime

    -- Анимация радуги в превью (пока открыта вкладка ESP / Colors)
    if rainbowEnabled and (currentTab == "visuals" or currentTab == "colors") then
        rainbowPreviewClock += deltaTime
        if rainbowPreviewClock >= 0.1 then
            rainbowPreviewClock = 0
            updateRainbow(os.clock())
            if refreshPreview then refreshPreview() end
        end
    end

    if fpsElapsed >= 0.25 then
        lastFps = math.floor(fpsFrames / fpsElapsed + 0.5)
        fpsFrames = 0
        fpsElapsed = 0
        perfGraph.fpsLabel.Text = "FPS: " .. tostring(lastFps)
        perfGraph.fpsLabel.TextColor3 = perfGraph.fpsColor(lastFps)
    end

    if performanceClock >= 0.5 then
        performanceClock = 0
        lastPing = readPing()

        if lastPing then
            perfGraph.pingLabel.Text = tf("Ping: %d ms", lastPing)
            perfGraph.pingLabel.TextColor3 = perfGraph.pingColor(lastPing)
        else
            perfGraph.pingLabel.Text = tx("Ping: N/A")
            perfGraph.pingLabel.TextColor3 = THEME.sub
        end
    end

    -- График FPS / Ping (пока открыта вкладка Home)
    if graphClock >= 0.25 and currentTab == "home" then
        graphClock = 0
        if perfGraph.push then
            perfGraph.push(lastFps, lastPing)
        end
    end
end)

table.insert(connections, performanceConnection)

task.spawn(function()
    while alive do
        task.wait(0.5)
        if not alive then break end

        if menu.Visible then
            stat.players.Text = tostring(math.max(0, #Players:GetPlayers() - 1))

            stat.tracked.Text = tostring(espInfo.tracked)

            stat.bots.Text = tostring(espInfo.bots)

            if currentTab == "players" and refreshPlayers then
                pcall(refreshPlayers)
            end
        end
    end
end)

--==================================================
-- START
--==================================================

task.spawn(function()
    while alive do
        task.wait(2)
        if not alive then break end
        pcall(saveSettingsNow)
    end
end)

applyLayout()
selectTab("home")
setStatus(false)
refreshPaths()
if refreshPreview then refreshPreview() end
setMenuOpen(true)

--==================================================
-- DRAWING OBJECTS
--==================================================

local getDrawing, nameString
do -- drawing objects
local drawingFolder = Instance.new("Folder")
drawingFolder.Name = "KekDrawings"
drawingFolder.Parent = gui

local function makeLine()
    local line = Instance.new("Frame")
    line.Name = "Bone"
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.BorderSizePixel = 0
    line.BackgroundColor3 = DEFAULT_COLOR
    line.Size = UDim2.fromOffset(1, 2)
    line.Visible = false
    line.Parent = drawingFolder
    return line
end

local function makeHeadCircle()
    local circle = Instance.new("Frame")
    circle.Name = "HeadCircle"
    circle.AnchorPoint = Vector2.new(0.5, 0.5)
    circle.Size = UDim2.fromOffset(16, 16)
    circle.BackgroundTransparency = 1
    circle.Visible = false
    circle.Parent = drawingFolder
    round(circle, 50)

    local stroke = Instance.new("UIStroke")
    stroke.Name = "Outline"
    stroke.Color = DEFAULT_COLOR
    stroke.Thickness = 2
    stroke.Parent = circle

    return circle, stroke
end

local function makeNameTag()
    local nameLabel = Instance.new("TextLabel")
    nameLabel.Name = "PlayerName"
    nameLabel.AnchorPoint = Vector2.new(0.5, 1)
    nameLabel.Size = UDim2.fromOffset(240, 20)
    nameLabel.BackgroundTransparency = 1
    nameLabel.BorderSizePixel = 0
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextSize = 13
    nameLabel.TextColor3 = DEFAULT_COLOR
    nameLabel.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
    nameLabel.TextStrokeTransparency = 0.25
    nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
    nameLabel.Text = "Player"
    nameLabel.Visible = false
    nameLabel.Parent = drawingFolder
    return nameLabel
end

-- Полоска здоровья: подложка + заполнение (внутри подложки)
local function makeHealthBar()
    local back = Instance.new("Frame")
    back.Name = "HpBack"
    back.AnchorPoint = Vector2.new(0.5, 1)
    back.Size = UDim2.fromOffset(44, 5)
    back.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
    back.BackgroundTransparency = 0.2
    back.BorderSizePixel = 0
    back.Visible = false
    back.Parent = drawingFolder
    round(back, 3)

    local fill = Instance.new("Frame")
    fill.Name = "HpFill"
    fill.Position = UDim2.fromOffset(1, 1)
    fill.Size = UDim2.fromOffset(42, 3)
    fill.BackgroundColor3 = Color3.fromRGB(95, 225, 125)
    fill.BorderSizePixel = 0
    fill.Parent = back
    round(fill, 2)

    return back, fill
end

local function makeTracer()
    local line = Instance.new("Frame")
    line.Name = "Tracer"
    line.AnchorPoint = Vector2.new(0.5, 0.5)
    line.BorderSizePixel = 0
    line.BackgroundColor3 = DEFAULT_COLOR
    line.Size = UDim2.fromOffset(1, 1)
    line.Visible = false
    line.Parent = drawingFolder
    return line
end

nameString = function(player)
    return player.DisplayName .. "  (@" .. player.Name .. ")"
end

getDrawing = function(key)
    if drawings[key] then
        return drawings[key]
    end

    local baseName
    if typeof(key) == "Instance" and key:IsA("Player") then
        baseName = nameString(key)
    else
        baseName = key.Name
    end

    local circle, stroke = makeHeadCircle()

    local hpBack, hpFill = makeHealthBar()

    local d = {
        head = circle,
        headStroke = stroke,
        nameTag = makeNameTag(),
        hpBack = hpBack,
        hpFill = hpFill,
        tracer = makeTracer(),
        lines = {},
        hidden = true,
        color = nil,
        baseName = baseName,
    }
    d.nameTag.Text = d.baseName

    for i = 1, 16 do
        d.lines[i] = makeLine()
    end

    drawings[key] = d
    return d
end
end -- drawing objects

local function hideDrawing(d)
    if d.hidden then return end
    d.hidden = true

    d.head.Visible = false
    d.nameTag.Visible = false
    d.hpBack.Visible = false
    d.tracer.Visible = false

    local lines = d.lines
    for i = 1, #lines do
        lines[i].Visible = false
    end
end

local function clearCharacterCache(character)
    if not character then return end
    skeletonCache[character] = nil
    local head = character:FindFirstChild("Head")
    if head then
        headSizeCache[head] = nil
    end
end

local function removeDrawing(key)
    local d = drawings[key]
    if d then
        d.head:Destroy()
        d.nameTag:Destroy()
        d.hpBack:Destroy()
        d.tracer:Destroy()

        for _, line in ipairs(d.lines) do
            line:Destroy()
        end

        drawings[key] = nil
    end

    colorCache[key] = nil

    if typeof(key) == "Instance" and key:IsA("Player") then
        clearCharacterCache(key.Character)
    else
        clearCharacterCache(key)
    end
end

--==================================================
-- PART SEARCH (одно сканирование потомков на персонажа)
--==================================================
local getSkeleton
do -- part search

local function getPart(character, objs, lows, ...)
    local names = {...}

    -- Direct children first
    for i = 1, #names do
        local part = character:FindFirstChild(names[i])
        if part and part:IsA("BasePart") then
            return part
        end
    end

    -- Case-insensitive + partial match (по заранее собранному списку)
    local keys = {}
    for i = 1, #names do
        keys[i] = names[i]:lower()
    end

    for i = 1, #objs do
        local low = lows[i]
        for k = 1, #keys do
            if low == keys[k] or low:find(keys[k], 1, true) then
                return objs[i]
            end
        end
    end

    return nil
end

local function limbEnd(part, sign)
    if not part then return nil end

    return part.Position
        + part.CFrame.UpVector * part.Size.Y * 0.5 * sign
end

local function buildParts(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return nil end

    local objs, lows = {}, {}
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") then
            objs[#objs + 1] = object
            lows[#lows + 1] = object.Name:lower()
        end
    end

    local function find(...)
        return getPart(character, objs, lows, ...)
    end

    local head = find("Head", "head", "HeadPart", "HeadHitbox")
    local torso = find("UpperTorso", "Torso", "Body", "Chest", "UpperBody", "HumanoidRootPart")
    local lower = find("LowerTorso", "Torso", "Body", "Chest", "LowerBody", "HumanoidRootPart")

    if not head or not torso or not lower then
        return nil
    end

    return {
        humanoid = humanoid,
        head = head,
        torso = torso,
        lower = lower,
        isR15 = character:FindFirstChild("UpperTorso", true) ~= nil,
        leftUpperArm = find("LeftUpperArm", "Left Arm", "LeftArm", "LeftUpper", "LeftShoulder"),
        leftLowerArm = find("LeftLowerArm", "LeftForearm", "LeftLower", "LeftElbow"),
        leftHand = find("LeftHand", "LeftWrist", "LeftPalm"),
        rightUpperArm = find("RightUpperArm", "Right Arm", "RightArm", "RightUpper", "RightShoulder"),
        rightLowerArm = find("RightLowerArm", "RightForearm", "RightLower", "RightElbow"),
        rightHand = find("RightHand", "RightWrist", "RightPalm"),
        leftUpperLeg = find("LeftUpperLeg", "Left Leg", "LeftLeg", "LeftUpper", "LeftThigh"),
        leftLowerLeg = find("LeftLowerLeg", "LeftShin", "LeftLower", "LeftKnee"),
        leftFoot = find("LeftFoot", "LeftAnkle"),
        rightUpperLeg = find("RightUpperLeg", "Right Leg", "RightLeg", "RightUpper", "RightThigh"),
        rightLowerLeg = find("RightLowerLeg", "RightShin", "RightLower", "RightKnee"),
        rightFoot = find("RightFoot", "RightAnkle"),
    }
end

local function partPos(part)
    return part and part.Position
end

local function setBone(A, B, i, a, b)
    if a and b then
        A[i] = a
        B[i] = b
    else
        A[i] = nil
        B[i] = nil
    end
end

-- Заполняет переиспользуемые массивы A/B (без создания таблиц каждый кадр).
-- Возвращает head, количество костей, humanoid.
getSkeleton = function(character, A, B)
    local now = os.clock()
    local cached = skeletonCache[character]
    local parts

    if cached then
        if cached.parts then
            if now - cached.time <= 3 and cached.parts.head.Parent then
                parts = cached.parts
            end
        elseif now - cached.time < 0.5 then
            return nil
        end
    end

    if not parts then
        parts = buildParts(character)
        skeletonCache[character] = {parts = parts or false, time = now}
        if not parts then
            return nil
        end
    end

    local head, torso, lower = parts.head, parts.torso, parts.lower
    if not torso.Parent or not lower.Parent then
        skeletonCache[character] = nil
        return nil
    end

    local tCF, lCF = torso.CFrame, lower.CFrame
    local tSize, lSize = torso.Size, lower.Size

    local neck = torso.Position + tCF.UpVector * tSize.Y * 0.5
    local waist = lower.Position - lCF.UpVector * lSize.Y * 0.5

    local leftShoulder = tCF:PointToWorldSpace(Vector3.new(-tSize.X * 0.5, tSize.Y * 0.4, 0))
    local rightShoulder = tCF:PointToWorldSpace(Vector3.new(tSize.X * 0.5, tSize.Y * 0.4, 0))
    local leftHip = lCF:PointToWorldSpace(Vector3.new(-lSize.X * 0.3, -lSize.Y * 0.5, 0))
    local rightHip = lCF:PointToWorldSpace(Vector3.new(lSize.X * 0.3, -lSize.Y * 0.5, 0))

    setBone(A, B, 1, head.Position, neck)
    setBone(A, B, 2, leftShoulder, rightShoulder)
    setBone(A, B, 3, neck, waist)
    setBone(A, B, 4, leftHip, rightHip)

    local lua = partPos(parts.leftUpperArm)
    local rua = partPos(parts.rightUpperArm)
    local lul = partPos(parts.leftUpperLeg)
    local rul = partPos(parts.rightUpperLeg)

    if parts.isR15 then
        setBone(A, B, 5, leftShoulder, lua)
        setBone(A, B, 6, lua, partPos(parts.leftLowerArm))
        setBone(A, B, 7, partPos(parts.leftLowerArm), partPos(parts.leftHand))
        setBone(A, B, 8, rightShoulder, rua)
        setBone(A, B, 9, rua, partPos(parts.rightLowerArm))
        setBone(A, B, 10, partPos(parts.rightLowerArm), partPos(parts.rightHand))
        setBone(A, B, 11, leftHip, lul)
        setBone(A, B, 12, lul, partPos(parts.leftLowerLeg))
        setBone(A, B, 13, partPos(parts.leftLowerLeg), partPos(parts.leftFoot))
        setBone(A, B, 14, rightHip, rul)
        setBone(A, B, 15, rul, partPos(parts.rightLowerLeg))
        setBone(A, B, 16, partPos(parts.rightLowerLeg), partPos(parts.rightFoot))
        return head, 16, parts.humanoid
    end

    setBone(A, B, 5, leftShoulder, lua)
    setBone(A, B, 6, lua, limbEnd(parts.leftUpperArm, -1))
    setBone(A, B, 7, rightShoulder, rua)
    setBone(A, B, 8, rua, limbEnd(parts.rightUpperArm, -1))
    setBone(A, B, 9, leftHip, lul)
    setBone(A, B, 10, lul, limbEnd(parts.leftUpperLeg, -1))
    setBone(A, B, 11, rightHip, rul)
    setBone(A, B, 12, rul, limbEnd(parts.rightUpperLeg, -1))
    return head, 12, parts.humanoid
end
end -- part search

--==================================================
-- NAME-COLOR SEARCH
--==================================================
local getPlayerColor, searchBudget
do -- name-color search

local function validColor(value)
    return typeof(value) == "Color3"
end

local ATTRIBUTE_COLOR_NAMES = {
    "NameColor",
    "NameColor3",
    "ESPColor",
    "PlayerColor",
    "DisplayNameColor",
    "NameColour",
    "TagColor",
    "OverheadColor"
}

local function getAttributeColor(object)
    if not object then return nil end

    for i = 1, #ATTRIBUTE_COLOR_NAMES do
        local value = object:GetAttribute(ATTRIBUTE_COLOR_NAMES[i])
        if validColor(value) then
            return value
        end
    end

    return nil
end

local function textMatchesPlayer(text, player)
    if typeof(text) ~= "string" then
        return false
    end

    local clean = text:gsub("^%s+", ""):gsub("%s+$", "")
    local lowerClean = clean:lower()
    local nameLower = player.Name:lower()
    local displayLower = player.DisplayName:lower()

    -- Exact matches (preferred)
    if clean == player.Name
        or clean == player.DisplayName
        or clean == "@" .. player.Name then
        return true
    end

    -- Lenient contains match for nametags that add extra text (levels, titles, etc.)
    if #nameLower >= 3 and lowerClean:find(nameLower, 1, true) then
        return true
    end
    if #displayLower >= 3 and lowerClean:find(displayLower, 1, true) then
        return true
    end

    return false
end

local COMMON_TAG_NAMES = {"NameTag", "NameLabel", "Username", "DisplayName", "PlayerName", "Overhead", "Name", "Tag"}

-- Ищет ТЕКСТОВУЮ МЕТКУ с ником игрока и возвращает сам объект (не цвет).
-- Дальше цвет читается прямо с метки (TextColor3) — это дёшево и всегда актуально.
local function findNameLabel(character, player)
    if not character then return nil end

    local function checkLabel(obj)
        if not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return nil end
        if textMatchesPlayer(obj.Text, player) then
            return obj
        end
        return nil
    end

    -- 1. Прямой поиск по персонажу
    for _, obj in ipairs(character:GetDescendants()) do
        local l = checkLabel(obj)
        if l then return l end
    end

    -- 2. Billboard'ы в PlayerGui, привязанные к этому персонажу (наш GUI пропускаем)
    local function checkBillboard(bg)
        if bg:IsA("BillboardGui") and bg.Adornee and bg.Adornee:IsDescendantOf(character) then
            for _, child in ipairs(bg:GetDescendants()) do
                local l = checkLabel(child)
                if l then return l end
            end
            local any = bg:FindFirstChildWhichIsA("TextLabel", true)
            if any then return any end
        end
        return nil
    end

    local pg = me:FindFirstChild("PlayerGui")
    if pg then
        for _, root in ipairs(pg:GetChildren()) do
            if root ~= gui then
                local l = checkBillboard(root)
                if l then return l end
                for _, obj in ipairs(root:GetDescendants()) do
                    l = checkBillboard(obj)
                    if l then return l end
                end
            end
        end
    end

    -- 3. Типичные имена
    for i = 1, #COMMON_TAG_NAMES do
        local tag = character:FindFirstChild(COMMON_TAG_NAMES[i], true)
        if tag and tag:IsA("BillboardGui") then
            local textLabel = tag:FindFirstChildWhichIsA("TextLabel", true)
            if textLabel then return textLabel end
        end
    end

    return nil
end

local function getUniquePlayerColor(player)
    local hue = (math.abs(player.UserId * 0.61803398875) % 1)
    return Color3.fromHSV(hue, 0.78, 1)
end

-- Дешёвые части авто-цвета (команда, атрибуты). Обновляются раз в 0.5с.
local function refreshCheapColors(player, entry, now)
    entry.cheapTime = now
    local character = player.Character

    -- 1. Цвет команды для тиммейтов (как в оригинале — высший приоритет)
    if isTeammateOf(player) and player.Team then
        entry.teamColor = player.Team.TeamColor.Color
    else
        entry.teamColor = nil
    end

    -- 2. Атрибуты
    entry.attrColor = getAttributeColor(player) or (character and getAttributeColor(character)) or nil

    -- 3. Запасные варианты
    local fb
    if player.Team then
        fb = player.Team.TeamColor.Color
    elseif not player.Neutral then
        fb = player.TeamColor.Color
    end
    entry.fallback = fb or getUniquePlayerColor(player)

    local d = drawings[player]
    if d then
        d.baseName = nameString(player)
    end
end

-- Бюджет тяжёлых поисков меток на кадр (выставляется в update)
searchBudget = 0

getPlayerColor = function(player)
    -- Радуга перекрывает всё остальное (цвет считается один раз за кадр в update)
    if rainbowEnabled then
        return currentRainbow
    end

    -- Ручные цвета (дёшево, применяются сразу)
    if colorMode == "all" and allColor then
        return allColor
    elseif colorMode == "enemies" or colorMode == "teammates" then
        local mate = isTeammateOf(player)
        if colorMode == "enemies" and enemyColor and not mate then
            return enemyColor
        elseif colorMode == "teammates" and teammateColor and mate then
            return teammateColor
        end
    end

    local now = os.clock()
    local entry = colorCache[player]
    if not entry then
        entry = {fails = 0, nextSearch = 0, cheapTime = 0}
        colorCache[player] = entry
    end

    if now - entry.cheapTime > 0.5 then
        local ok = pcall(refreshCheapColors, player, entry, now)
        if not ok then
            entry.cheapTime = now
            entry.fallback = entry.fallback or getUniquePlayerColor(player)
        end
    end

    -- Метка с ником: если уже найдена — цвет читается с неё ЖИВЬЁМ (без задержки)
    local label = entry.label
    if label and not label.Parent then
        label = nil
        entry.label = nil
        entry.fails = 0
        entry.nextSearch = 0
    end

    -- Не нашли — ищем (не больше пары поисков за кадр; при неудаче пауза растёт 0.5с → 8с)
    if not label and searchBudget > 0 and now >= entry.nextSearch then
        local character = player.Character
        if character then
            searchBudget -= 1
            local ok, found = pcall(findNameLabel, character, player)
            if ok and found then
                entry.label = found
                entry.fails = 0
                label = found
            else
                entry.fails += 1
                entry.nextSearch = now + math.min(0.5 * 2 ^ (entry.fails - 1), 8)
            end
        end
    end

    if entry.teamColor then
        return entry.teamColor
    end
    if label then
        return label.TextColor3
    end
    return entry.attrColor or entry.fallback or getUniquePlayerColor(player)
end
end -- name-color search

playerColorProvider = getPlayerColor

--==================================================
-- CAMERA PROJECTION
--==================================================
do -- camera + update

-- Размер головы на экране по 8 углам Head. Кэш 0.05с, без лишних таблиц.
local function getHeadScreenSize(camera, head)
    local now = os.clock()
    local cached = headSizeCache[head]
    if cached and now - cached.time < 0.05 then
        return cached.size
    end

    local minX, minY = math.huge, math.huge
    local maxX, maxY = -math.huge, -math.huge
    local found = false

    local cf = head.CFrame
    local hs = head.Size
    local hx, hy, hz = hs.X * 0.5, hs.Y * 0.5, hs.Z * 0.5

    for xi = 0, 1 do
        local x = (xi * 2 - 1) * hx
        for yi = 0, 1 do
            local y = (yi * 2 - 1) * hy
            for zi = 0, 1 do
                local z = (zi * 2 - 1) * hz
                local point = camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(x, y, z)))

                if point.Z > 0 then
                    found = true
                    if point.X < minX then minX = point.X end
                    if point.X > maxX then maxX = point.X end
                    if point.Y < minY then minY = point.Y end
                    if point.Y > maxY then maxY = point.Y end
                end
            end
        end
    end

    local size = 0
    if found then
        size = math.clamp(math.max(maxX - minX, maxY - minY), 2, 200)
    end

    if cached then
        cached.size = size
        cached.time = now
    else
        headSizeCache[head] = {size = size, time = now}
    end

    return size
end

-- Ставит рамку-линию между двумя экранными точками
local function placeLine(line, x1, y1, x2, y2, thick)
    local dx, dy = x2 - x1, y2 - y1

    line.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
    line.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), thick)
    line.Rotation = math.deg(math.atan2(dy, dx))

    if not line.Visible then
        line.Visible = true
    end
end

local function updateLine(camera, line, a, b, thick)
    local p1, on1 = camera:WorldToViewportPoint(a)
    local p2, on2 = camera:WorldToViewportPoint(b)

    if not on1 or not on2 or p1.Z <= 0 or p2.Z <= 0 then
        if line.Visible then
            line.Visible = false
        end
        return
    end

    placeLine(line, p1.X, p1.Y, p2.X, p2.Y, thick)
end

--==================================================
-- UPDATE
--==================================================

--==================================================
-- RADAR (мини-радар вокруг камеры)
--==================================================
local radar = {count = 0, cf = CFrame.new()}
do -- radar
local RADAR_MAX = 700 -- с запасом под 500 ботов + игроков

local radarFrame = new("Frame", {
    Name = "Radar",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.88, 0.3),
    Size = UDim2.fromOffset(radarSize, radarSize),
    BackgroundColor3 = Color3.fromRGB(10, 10, 16),
    BackgroundTransparency = 0.3,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 4,
    Parent = uiRoot,
})
new("UICorner", {CornerRadius = UDim.new(0.5, 0), Parent = radarFrame})

local radarStroke = addStroke(radarFrame, THEME.accent, 2, 0.15)
onAccent(function()
    radarStroke.Color = THEME.accent
end)

for _, rot in ipairs({0, 90}) do
    new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, -14, 0, 1),
        Rotation = rot,
        BackgroundColor3 = Color3.new(1, 1, 1),
        BackgroundTransparency = 0.85,
        BorderSizePixel = 0,
        ZIndex = 4,
        Parent = radarFrame,
    })
end

local radarRing = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(0.5, 0.5),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 4,
    Parent = radarFrame,
})
new("UICorner", {CornerRadius = UDim.new(0.5, 0), Parent = radarRing})
addStroke(radarRing, Color3.new(1, 1, 1), 1, 0.85)

local youDot = new("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(7, 7),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    ZIndex = 6,
    Parent = radarFrame,
})
new("UICorner", {CornerRadius = UDim.new(0.5, 0), Parent = youDot})

local radarDots = {}
local function makeRadarDot()
    local dot = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(6, 6),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 5,
        Parent = radarFrame,
    })
    new("UICorner", {CornerRadius = UDim.new(0.5, 0), Parent = dot})
    return dot
end
for i = 1, 64 do
    radarDots[i] = makeRadarDot()
end

makeDraggable(radarFrame, radarFrame, function()
    return Vector2.new(radarSize, radarSize)
end)

function radar.begin(camera)
    radar.count = 0
    radar.cf = camera.CFrame
    if not radarFrame.Visible then
        radarFrame.Visible = true
    end
    if radarFrame.Size.X.Offset ~= radarSize then
        radarFrame.Size = UDim2.fromOffset(radarSize, radarSize)
    end
end

function radar.add(pos, color, small)
    local n = radar.count + 1
    if n > RADAR_MAX then return end
    radar.count = n

    local rel = radar.cf:PointToObjectSpace(pos)
    local r = radarSize * 0.5 - 6
    local px = rel.X / radarRange * r
    local py = rel.Z / radarRange * r -- вперёд = минус Z = вверх на радаре

    local mag = math.sqrt(px * px + py * py)
    local edge = mag > r
    if edge then
        px = px / mag * r
        py = py / mag * r
    end

    local dot = radarDots[n]
    if not dot then
        dot = makeRadarDot() -- точки создаются по мере необходимости
        radarDots[n] = dot
    end
    dot.Position = UDim2.new(0.5, px, 0.5, py)
    dot.BackgroundColor3 = color
    dot.BackgroundTransparency = edge and 0.55 or 0
    dot.Size = small and UDim2.fromOffset(4, 4) or UDim2.fromOffset(6, 6)
    dot.Visible = true
end

function radar.finish()
    for i = radar.count + 1, #radarDots do
        local dot = radarDots[i]
        if dot.Visible then
            dot.Visible = false
        else
            break
        end
    end
end

function radar.hide()
    if radarFrame.Visible then
        radarFrame.Visible = false
    end
end
end -- radar

--==================================================
-- NPC / MOBS TRACKING
--==================================================
local NPC_COLOR = Color3.fromRGB(255, 170, 60)
local npcModels = {}
local setNpcTracking

-- фильтры по имени: «только» (include) и «игнорировать» (exclude)
local function botNameAllowed(lname)
    local inc = bot.includeList
    if #inc > 0 then
        local found = false
        for i = 1, #inc do
            if string.find(lname, inc[i], 1, true) then
                found = true
                break
            end
        end
        if not found then return false end
    end

    local exc = bot.excludeList
    for i = 1, #exc do
        if string.find(lname, exc[i], 1, true) then
            return false
        end
    end
    return true
end

do -- npc tracking
local npcActive = false
local npcScanToken = 0
local npcConn

local function considerNpc(inst)
    if inst.ClassName == "Humanoid" then
        local model = inst.Parent
        if model and model:IsA("Model") and model ~= me.Character and not Players:GetPlayerFromCharacter(model) then
            if not npcModels[model] then
                npcModels[model] = {lname = string.lower(model.Name), ver = -1, ok = true}
            end
        end
    end
end

setNpcTracking = function(on)
    if on == npcActive then return end
    npcActive = on
    npcScanToken += 1
    local token = npcScanToken

    if on then
        -- первичный поиск (порциями, чтобы не просаживать FPS) + подписка на новые
        task.spawn(function()
            local list = workspace:GetDescendants()
            for i = 1, #list do
                if token ~= npcScanToken or not alive then return end
                considerNpc(list[i])
                if i % 1500 == 0 then
                    task.wait()
                end
            end
        end)
        npcConn = workspace.DescendantAdded:Connect(considerNpc)
    else
        if npcConn then
            npcConn:Disconnect()
            npcConn = nil
        end
        for model in pairs(npcModels) do
            npcModels[model] = nil
            removeDrawing(model)
        end
    end
end

table.insert(connections, {
    Disconnect = function()
        npcScanToken += 1
        if npcConn then
            npcConn:Disconnect()
            npcConn = nil
        end
    end
})
end -- npc tracking

--==================================================
-- UPDATE
--==================================================
local RENDER_NAME = "KekSkeletonESP"
local boneA, boneB = {}, {}
local lastError
local F = {} -- параметры текущего кадра

-- Рисует одну цель (игрока или NPC). Возвращает дистанцию, если цель нарисована.
local function processTarget(key, character, player)
    local head, boneCount, humanoid
    if character then
        head, boneCount, humanoid = getSkeleton(character, boneA, boneB)
    end

    if head and humanoid and humanoid.Parent and humanoid.Health > 0 then
        local camera = F.camera
        local dist = (head.Position - F.camPos).Magnitude

        -- у ботов отдельные настройки отображения и своя дистанция
        local isBot = (player == nil)
        local sNames, sHeads, sLines, sHealth, sDist, sTracers, maxD
        if isBot then
            sNames, sHeads, sLines = bot.names, bot.heads, bot.lines
            sHealth, sDist, sTracers = bot.health, bot.distance, bot.tracers
            maxD = bot.maxDist
        else
            sNames, sHeads, sLines = showNames, showHeads, showLines
            sHealth, sDist, sTracers = showHealth, showDistance, showTracers
            maxD = F.limit
        end

        if dist <= maxD then
            local d = getDrawing(key)
            d.hidden = false

            local color
            if isBot then
                if bot.rainbow then
                    color = currentRainbow
                else
                    color = bot.color or NPC_COLOR
                end
            elseif rainbowEnabled then
                color = currentRainbow
            else
                color = getPlayerColor(player)
            end

            local lines = d.lines

            -- Цвет пишем только если он изменился
            if d.color ~= color then
                d.color = color
                d.headStroke.Color = color
                d.nameTag.TextColor3 = color
                d.tracer.BackgroundColor3 = color
                for k = 1, #lines do
                    lines[k].BackgroundColor3 = color
                end
            end

            local thick = F.thick
            if d.thick ~= thick then
                d.thick = thick
                d.headStroke.Thickness = thick
            end

            local hp, headOnScreen = camera:WorldToViewportPoint(head.Position)
            local headVisible = headOnScreen and hp.Z > 0
            local headSize = (sHeads and headVisible) and getHeadScreenSize(camera, head) or 0

            if sHeads and headVisible and headSize > 0 then
                d.head.Position = UDim2.fromOffset(hp.X, hp.Y)
                d.head.Size = UDim2.fromOffset(headSize, headSize)
                if not d.head.Visible then
                    d.head.Visible = true
                end
            elseif d.head.Visible then
                d.head.Visible = false
            end

            -- Ник и/или дистанция (текст пересобираем только при изменении)
            local tagVisible = false
            local tagY = hp.Y - (headSize * 0.5 + 5)

            if (sNames or sDist) and headVisible then
                local m = sDist and (math.floor(dist / 2 + 0.5) * 2) or -1

                local unit = tx("m")

                if d.shownDist ~= m or d.shownNames ~= sNames or d.shownBase ~= d.baseName or d.shownUnit ~= unit then
                    d.shownDist = m
                    d.shownNames = sNames
                    d.shownBase = d.baseName
                    d.shownUnit = unit

                    if sNames and sDist then
                        d.nameTag.Text = d.baseName .. "  [" .. m .. unit .. "]"
                    elseif sNames then
                        d.nameTag.Text = d.baseName
                    else
                        d.nameTag.Text = "[" .. m .. unit .. "]"
                    end
                end

                d.nameTag.Position = UDim2.fromOffset(hp.X, tagY)
                if not d.nameTag.Visible then
                    d.nameTag.Visible = true
                end
                tagVisible = true
            elseif d.nameTag.Visible then
                d.nameTag.Visible = false
            end

            -- Полоска здоровья над ником
            if sHealth and headVisible then
                local maxHealth = humanoid.MaxHealth
                local ratio = (maxHealth > 0) and math.clamp(humanoid.Health / maxHealth, 0, 1) or 0
                local w = math.floor(42 * ratio + 0.5)

                if d.hpW ~= w then
                    d.hpW = w
                    d.hpFill.Size = UDim2.fromOffset(w, 3)
                    d.hpFill.BackgroundColor3 = Color3.fromHSV(ratio * 0.33, 0.85, 1)
                end

                d.hpBack.Position = UDim2.fromOffset(hp.X, tagVisible and (tagY - 22) or (tagY - 2))
                if not d.hpBack.Visible then
                    d.hpBack.Visible = true
                end
            elseif d.hpBack.Visible then
                d.hpBack.Visible = false
            end

            -- Трейсер: от выбранной точки экрана к поясу цели
            local tracer = d.tracer
            local target = boneB[3]
            if sTracers and target then
                local tp, tOn = camera:WorldToViewportPoint(target)
                if tOn and tp.Z > 0 then
                    placeLine(tracer, F.originX, F.originY, tp.X, tp.Y, F.tracerThick)
                elseif tracer.Visible then
                    tracer.Visible = false
                end
            elseif tracer.Visible then
                tracer.Visible = false
            end

            if sLines then
                for k = 1, #lines do
                    local a, b = boneA[k], boneB[k]
                    if k <= boneCount and a and b then
                        updateLine(camera, lines[k], a, b, thick)
                    elseif lines[k].Visible then
                        lines[k].Visible = false
                    end
                end
            else
                for k = 1, #lines do
                    if lines[k].Visible then
                        lines[k].Visible = false
                    end
                end
            end

            if F.radarOn and (not isBot or bot.radar) then
                radar.add(head.Position, color, isBot)
            end

            return dist
        end
    end

    local d = drawings[key]
    if d then
        hideDrawing(d)
    end
    return nil
end

local function update()
    if not alive or not gui.Parent then
        return
    end

    if not enabled then
        radar.hide()
        return
    end

    local camera = workspace.CurrentCamera
    if not camera then return end

    local now = os.clock()

    if rainbowEnabled or bot.rainbow then
        updateRainbow(now)
    end

    if now - playersCacheTime > 0.5 then
        playersCache = Players:GetPlayers()
        playersCacheTime = now
    end
    local players = playersCache

    searchBudget = 2
    setNpcTracking(bot.enabled)

    local vp = camera.ViewportSize
    local thick = lineThickness

    F.camera = camera
    F.camPos = camera.CFrame.Position
    F.limit = maxDistance
    F.thick = thick
    F.tracerThick = math.max(1, thick - 1)
    F.originX = vp.X * 0.5
    F.originY = (tracerOrigin == "top") and 0 or ((tracerOrigin == "center") and vp.Y * 0.5 or vp.Y)
    F.radarOn = radarEnabled

    if F.radarOn then
        radar.begin(camera)
    else
        radar.hide()
    end

    local tracked = 0
    local botsDrawn = 0
    local filter = espFilter

    for i = 1, #players do
        local player = players[i]

        if player ~= me then
            local skip = ignoredPlayers[player] == true

            -- Фильтр целей: All / Enemies / Allies
            if not skip and filter ~= "all" then
                local mate = isTeammateOf(player)
                if (filter == "enemies" and mate) or (filter == "allies" and not mate) then
                    skip = true
                end
            end

            local dist
            if not skip then
                dist = processTarget(player, player.Character, player)
            else
                local d = drawings[player]
                if d then
                    hideDrawing(d)
                end
            end

            if dist then
                tracked += 1
            end
        end
    end

    -- Боты / NPC (отдельные настройки на вкладке Bots)
    if bot.enabled then
        local limit = bot.limit
        for model, entry in pairs(npcModels) do
            if not model.Parent or not model:IsDescendantOf(workspace) then
                npcModels[model] = nil
                removeDrawing(model)
            else
                if entry.ver ~= bot.fver then
                    entry.ver = bot.fver
                    entry.ok = botNameAllowed(entry.lname)
                end

                if entry.ok and botsDrawn < limit then
                    if processTarget(model, model, nil) then
                        botsDrawn += 1
                    end
                else
                    local d = drawings[model]
                    if d then
                        hideDrawing(d)
                    end
                end
            end
        end
        tracked += botsDrawn
    end

    if F.radarOn then
        radar.finish()
    end

    espInfo.tracked = tracked
    espInfo.bots = botsDrawn
end

-- BindToRenderStep сразу после камеры: линии не отстают при быстром повороте
RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function()
    local ok, err = pcall(update)
    if not ok and err ~= lastError then
        lastError = err
        warn("[Kek] " .. tostring(err))
    end
end)

table.insert(connections, {
    Disconnect = function()
        pcall(function()
            RunService:UnbindFromRenderStep(RENDER_NAME)
        end)
    end
})
end -- camera + update

--==================================================
-- SKELETONESP TOGGLE (связка с интерфейсом)
--==================================================

onSkeletonToggled = function(value)
    if not value then
        for _, d in pairs(drawings) do
            hideDrawing(d)
        end
    end

    setStatus(value)
    notify(
        value and "Skeleton ESP enabled" or "Skeleton ESP disabled",
        value and THEME.good or THEME.sub
    )
end

--==================================================
-- PLAYER EVENTS + CLEANUP
--==================================================
do -- player events + cleanup

local playerConns = {}

local function invalidateColor(player)
    colorCache[player] = nil
end

local function watchPlayer(player)
    if player == me or playerConns[player] then return end

    local list = {}
    playerConns[player] = list

    local function invalidate()
        invalidateColor(player)
    end

    list[#list + 1] = player:GetPropertyChangedSignal("Team"):Connect(invalidate)
    list[#list + 1] = player:GetPropertyChangedSignal("TeamColor"):Connect(invalidate)
    list[#list + 1] = player:GetPropertyChangedSignal("Neutral"):Connect(invalidate)
    list[#list + 1] = player.CharacterAdded:Connect(function(char)
        clearCharacterCache(char)
        invalidate()
    end)
    list[#list + 1] = player.CharacterRemoving:Connect(clearCharacterCache)
end

local function unwatchPlayer(player)
    local list = playerConns[player]
    if not list then return end
    for _, c in ipairs(list) do
        c:Disconnect()
    end
    playerConns[player] = nil
end

for _, player in ipairs(Players:GetPlayers()) do
    watchPlayer(player)
end

table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))

table.insert(connections, Players.PlayerRemoving:Connect(function(player)
    removeDrawing(player)
    unwatchPlayer(player)
end))

-- Смена своей команды сбрасывает кэш цветов всех игроков
local function invalidateAllColors()
    for player in pairs(colorCache) do
        colorCache[player] = nil
    end
end

table.insert(connections, me:GetPropertyChangedSignal("Team"):Connect(invalidateAllColors))
table.insert(connections, me:GetPropertyChangedSignal("TeamColor"):Connect(invalidateAllColors))

local function shutdown()
    if not alive then return end
    pcall(saveSettingsNow)
    alive = false

    for _, connection in ipairs(connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end

    for player in pairs(playerConns) do
        unwatchPlayer(player)
    end

    for player in pairs(drawings) do
        removeDrawing(player)
    end

    pcall(function()
        gui:Destroy()
    end)

    if kekEnv.__KekCleanup == shutdown then
        kekEnv.__KekCleanup = nil
    end
end

close.Activated:Connect(shutdown)
kekEnv.__KekCleanup = shutdown
end -- player events + cleanup

-- Поднимаем меню поверх линий ESP (последний ребёнок рисуется сверху)
uiRoot.Parent = nil
uiRoot.Parent = gui

end)

-- Если при запуске что-то пошло не так — показываем текст ошибки на экране
-- (на телефоне нет консоли), копируем его в буфер и пишем в консоль.
if not __kekOk then
    local msg = tostring(__kekErr)
    warn("[Kek] startup error: " .. msg)
    pcall(function()
        if setclipboard then setclipboard(msg) end
    end)
    pcall(function()
        local pg = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
        local old = pg:FindFirstChild("KekError")
        if old then old:Destroy() end

        local g = Instance.new("ScreenGui")
        g.Name = "KekError"
        g.ResetOnSpawn = false
        g.IgnoreGuiInset = true
        g.DisplayOrder = 100
        g.Parent = pg

        local b = Instance.new("TextButton")
        b.AnchorPoint = Vector2.new(0.5, 0.5)
        b.Position = UDim2.fromScale(0.5, 0.5)
        b.Size = UDim2.new(0.9, 0, 0.55, 0)
        b.BackgroundColor3 = Color3.fromRGB(40, 16, 22)
        b.TextColor3 = Color3.fromRGB(255, 225, 225)
        b.Font = Enum.Font.GothamMedium
        b.TextSize = 14
        b.TextWrapped = true
        b.TextYAlignment = Enum.TextYAlignment.Top
        b.Text = "Kek: startup error / ошибка запуска (text copied / текст скопирован)\n\n" .. msg .. "\n\n[tap to close / нажмите, чтобы закрыть]"
        b.Parent = g

        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 14)
        c.Parent = b
        local p = Instance.new("UIPadding")
        p.PaddingLeft = UDim.new(0, 14)
        p.PaddingTop = UDim.new(0, 12)
        p.PaddingRight = UDim.new(0, 14)
        p.Parent = b

        b.Activated:Connect(function() g:Destroy() end)
    end)
end
