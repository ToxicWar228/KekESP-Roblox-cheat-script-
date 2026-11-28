
--==================================================
-- KEK SKELETON VISUALIZER
-- By ToxicWar [AI code]
-- UI v2: tabs, switches, toasts, hotkey
--==================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Stats = game:GetService("Stats")

local me = Players.LocalPlayer
local playerGui = me:WaitForChild("PlayerGui")

-- Если скрипт запущен повторно — аккуратно гасим прошлую копию (соединения, отрисовку)
local kekEnv = (getgenv and getgenv()) or _G
if type(kekEnv.__KekCleanup) == "function" then
    pcall(kekEnv.__KekCleanup)
end

local oldGui = playerGui:FindFirstChild("KekGUI")
if oldGui then oldGui:Destroy() end

local alive = true
local enabled = false
local showNames = true
local showHeads = true
local showLines = true
local maxDistance = math.huge -- math.huge = без ограничения

-- Color overrides
local colorMode = nil -- nil = auto, "all", "enemies", "teammates"
local allColor = nil
local enemyColor = nil
local teammateColor = nil

-- ESP path preference
local espPath = "auto" -- auto, standard, custom, nameonly

local drawings = {}
local connections = {}
local colorCache = {}
local skeletonCache = setmetatable({}, {__mode = "k"})
local headSizeCache = setmetatable({}, {__mode = "k"})
local colorScanClock = 0
local playersCache = {}
local playersCacheTime = 0

local DEFAULT_COLOR = Color3.fromRGB(170, 115, 255)

local onSkeletonToggled -- задаётся ниже, после загрузки логики ESP

--==================================================
-- THEME + HELPERS
--==================================================

local THEME = {
    bg        = Color3.fromRGB(17, 17, 25),
    header    = Color3.fromRGB(22, 22, 33),
    card      = Color3.fromRGB(30, 30, 44),
    cardHover = Color3.fromRGB(38, 38, 56),
    stroke    = Color3.fromRGB(52, 50, 76),
    off       = Color3.fromRGB(62, 61, 86),
    accent    = Color3.fromRGB(140, 95, 255),
    accentDim = Color3.fromRGB(64, 48, 118),
    blue      = Color3.fromRGB(96, 165, 250),
    text      = Color3.fromRGB(242, 242, 252),
    sub       = Color3.fromRGB(150, 150, 174),
    good      = Color3.fromRGB(95, 225, 125),
    warn      = Color3.fromRGB(255, 205, 75),
    bad       = Color3.fromRGB(255, 85, 85),
}

local WINDOW_W, WINDOW_H = 320, 440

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

local function hover(btn, base, over)
    btn.AutoButtonColor = false
    btn.MouseEnter:Connect(function()
        tween(btn, {BackgroundColor3 = over}, 0.12)
    end)
    btn.MouseLeave:Connect(function()
        tween(btn, {BackgroundColor3 = base}, 0.12)
    end)
end

local function makeButton(parent, name, text, size, position)
    local b = new("TextButton", {
        Name = name,
        Text = text,
        Size = size,
        Position = position,
        BackgroundColor3 = THEME.card,
        TextColor3 = THEME.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Parent = parent,
    })
    round(b, 8)
    hover(b, THEME.card, THEME.cardHover)
    return b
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

-- Всё меню лежит в uiRoot, чтобы его можно было поднять поверх линий ESP
local uiRoot = new("Frame", {
    Name = "UIRoot",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Active = false,
    Parent = gui,
})

local menu = new("Frame", {
    Name = "MainMenu",
    Size = UDim2.fromOffset(WINDOW_W, WINDOW_H),
    Position = UDim2.new(0.5, -WINDOW_W / 2, 0.5, -WINDOW_H / 2),
    BackgroundColor3 = THEME.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = uiRoot,
})
round(menu, 14)
addStroke(menu, THEME.accent, 1.5, 0.35)

--==================================================
-- HEADER
--==================================================

local header = new("Frame", {
    Name = "Header",
    Size = UDim2.new(1, 0, 0, 46),
    BackgroundColor3 = THEME.header,
    BorderSizePixel = 0,
    Parent = menu,
})
round(header, 14) -- верхние углы повторяют скругление меню
new("Frame", { -- заполнитель, чтобы нижний край шапки остался прямым
    Name = "HeaderSquare",
    Size = UDim2.new(1, 0, 0, 14),
    Position = UDim2.new(0, 0, 1, -14),
    BackgroundColor3 = THEME.header,
    BorderSizePixel = 0,
    Parent = header,
})

local logo = new("Frame", {
    Name = "Logo",
    Size = UDim2.fromOffset(28, 28),
    Position = UDim2.fromOffset(12, 9),
    BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0,
    Parent = header,
})
round(logo, 8)
new("UIGradient", {
    Color = ColorSequence.new(THEME.accent, THEME.blue),
    Rotation = 45,
    Parent = logo,
})
local logoText = label(logo, "K", 16, Color3.new(1, 1, 1), Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
logoText.Size = UDim2.fromScale(1, 1)

local title = label(header, "Kek", 16, THEME.text, Enum.Font.GothamBold)
title.Name = "Title"
title.Size = UDim2.new(1, -150, 0, 18)
title.Position = UDim2.fromOffset(48, 7)
title.Active = true

local subtitle = label(header, "Skeleton Visualizer  •  by ToxicWar", 10, THEME.sub)
subtitle.Size = UDim2.new(1, -150, 0, 14)
subtitle.Position = UDim2.fromOffset(48, 25)

local function headerButton(name, text, xOffset)
    local b = new("TextButton", {
        Name = name,
        Text = text,
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.new(1, xOffset, 0, 9),
        BackgroundColor3 = THEME.card,
        TextColor3 = THEME.sub,
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Parent = header,
    })
    round(b, 8)
    return b
end

local minimize = headerButton("Minimize", "–", -72)
local close = headerButton("Close", "×", -38)
close.TextSize = 20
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

local headerLine = new("Frame", {
    Size = UDim2.new(1, 0, 0, 2),
    Position = UDim2.fromOffset(0, 46),
    BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0,
    Parent = menu,
})
new("UIGradient", {
    Color = ColorSequence.new(THEME.accent, THEME.blue),
    Parent = headerLine,
})

--==================================================
-- TABS
--==================================================

local tabBar = new("Frame", {
    Name = "TabBar",
    Size = UDim2.new(1, -24, 0, 34),
    Position = UDim2.fromOffset(12, 58),
    BackgroundColor3 = THEME.header,
    BorderSizePixel = 0,
    Parent = menu,
})
round(tabBar, 10)
padding(tabBar, 3, 3, 3, 3)
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 3),
    Parent = tabBar,
})

local pagesHolder = new("Frame", {
    Name = "Pages",
    Size = UDim2.new(1, -24, 1, -144),
    Position = UDim2.fromOffset(12, 102),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    Parent = menu,
})

local pages, tabButtons = {}, {}
local currentTab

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
        Padding = UDim.new(0, 6),
        Parent = page,
    })
    padding(page, 3, 3, 7, 4) -- запас под обводку (UIStroke рисуется снаружи рамки) и полосу прокрутки
    pages[id] = page
    return page
end

local function selectTab(id)
    currentTab = id
    for pid, page in pairs(pages) do
        page.Visible = (pid == id)
    end
    for tid, btn in pairs(tabButtons) do
        local active = (tid == id)
        tween(btn, {
            BackgroundColor3 = active and THEME.accent or THEME.header,
            TextColor3 = active and Color3.new(1, 1, 1) or THEME.sub,
        }, 0.15)
    end
end

local function makeTab(id, text, order)
    local btn = new("TextButton", {
        Name = "Tab_" .. id,
        Text = text,
        Size = UDim2.new(1 / 3, -2, 1, 0),
        BackgroundColor3 = THEME.header,
        TextColor3 = THEME.sub,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        LayoutOrder = order,
        Parent = tabBar,
    })
    round(btn, 8)
    btn.Activated:Connect(function() selectTab(id) end)
    tabButtons[id] = btn
    return btn
end

makeTab("main", "Main", 1)
makeTab("colors", "Colors", 2)
makeTab("path", "Path", 3)

local mainPage = makePage("main")
local colorsPage = makePage("colors")
local pathPage = makePage("path")

--==================================================
-- FOOTER + TOASTS
--==================================================

local footer = new("Frame", {
    Name = "Footer",
    Size = UDim2.new(1, 0, 0, 36),
    Position = UDim2.new(0, 0, 1, -36),
    BackgroundColor3 = THEME.header,
    BorderSizePixel = 0,
    Parent = menu,
})
round(footer, 14) -- нижние углы повторяют скругление меню
new("Frame", { -- заполнитель, чтобы верхний край панели остался прямым
    Name = "FooterSquare",
    Size = UDim2.new(1, 0, 0, 14),
    Position = UDim2.fromOffset(0, 0),
    BackgroundColor3 = THEME.header,
    BorderSizePixel = 0,
    Parent = footer,
})

local statusDot = new("Frame", {
    Size = UDim2.fromOffset(8, 8),
    Position = UDim2.fromOffset(14, 14),
    BackgroundColor3 = THEME.off,
    BorderSizePixel = 0,
    Parent = footer,
})
round(statusDot, 4)

local statusText = label(footer, "Idle", 11, THEME.sub)
statusText.Size = UDim2.new(0.5, -30, 1, 0)
statusText.Position = UDim2.fromOffset(28, 0)

local telegramBtn = new("TextButton", {
    Name = "TelegramBtn",
    Text = "Telegram",
    Size = UDim2.fromOffset(82, 24),
    Position = UDim2.new(1, -94, 0, 6),
    BackgroundColor3 = Color3.fromRGB(34, 110, 165),
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 11,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Parent = footer,
})
round(telegramBtn, 7)
hover(telegramBtn, Color3.fromRGB(34, 110, 165), Color3.fromRGB(48, 132, 192))

local hint = label(footer, "RShift — скрыть", 10, THEME.sub, Enum.Font.Gotham, Enum.TextXAlignment.Right)
hint.Size = UDim2.fromOffset(90, 36)
hint.Position = UDim2.new(1, -190, 0, 0)

local toast = new("TextLabel", {
    Name = "Toast",
    Size = UDim2.new(1, -40, 0, 30),
    AnchorPoint = Vector2.new(0.5, 1),
    Position = UDim2.new(0.5, 0, 1, -46),
    BackgroundColor3 = THEME.card,
    BackgroundTransparency = 1,
    TextTransparency = 1,
    Text = "",
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    BorderSizePixel = 0,
    ZIndex = 20,
    Parent = menu,
})
round(toast, 8)
local toastStroke = addStroke(toast, THEME.accent, 1, 1)
toastStroke.Parent = toast

local toastToken = 0
local function notify(text, color)
    toastToken += 1
    local token = toastToken
    toast.Text = text
    toastStroke.Color = color or THEME.accent
    tween(toast, {BackgroundTransparency = 0.05, TextTransparency = 0}, 0.15)
    tween(toastStroke, {Transparency = 0.2}, 0.15)
    task.delay(2.2, function()
        if token ~= toastToken or not toast.Parent then return end
        tween(toast, {BackgroundTransparency = 1, TextTransparency = 1}, 0.25)
        tween(toastStroke, {Transparency = 1}, 0.25)
    end)
end

local function setStatus(isOn)
    statusText.Text = isOn and "ESP active" or "Idle"
    tween(statusDot, {BackgroundColor3 = isOn and THEME.good or THEME.off}, 0.2)
end

--==================================================
-- COMPONENTS
--==================================================

local function sectionLabel(parent, text, order)
    local l = label(parent, string.upper(text), 10, THEME.sub, Enum.Font.GothamBold)
    l.Size = UDim2.new(1, 0, 0, 16)
    l.LayoutOrder = order
    padding(l, 4, 0, 0, 0)
    return l
end

-- Строка с переключателем. Возвращает {Set, Get}
local function toggleRow(parent, order, titleText, subText, height, initial, onChange)
    local row = new("TextButton", {
        Name = "Row_" .. titleText,
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = THEME.card,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = parent,
    })
    round(row, 10)
    local rowStroke = addStroke(row, THEME.stroke, 1, 0.4)
    hover(row, THEME.card, THEME.cardHover)

    local t = label(row, titleText, 13, THEME.text, Enum.Font.GothamBold)
    t.Size = UDim2.new(1, -70, 0, 18)
    local titleY = subText and math.floor((height - 32) / 2) or math.floor((height - 18) / 2)
    t.Position = UDim2.fromOffset(12, titleY)

    if subText then
        local s = label(row, subText, 10, THEME.sub)
        s.Size = UDim2.new(1, -70, 0, 14)
        s.Position = UDim2.fromOffset(12, titleY + 18)
    end

    local track = new("Frame", {
        Size = UDim2.fromOffset(40, 22),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        BackgroundColor3 = initial and THEME.accent or THEME.off,
        BorderSizePixel = 0,
        Parent = row,
    })
    round(track, 11)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(16, 16),
        Position = initial and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Parent = track,
    })
    round(knob, 8)

    local state = initial
    local api = {}

    function api.Set(value, silent)
        state = value and true or false
        tween(track, {BackgroundColor3 = state and THEME.accent or THEME.off}, 0.15)
        tween(knob, {Position = state and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)}, 0.15)
        tween(rowStroke, {
            Color = state and THEME.accent or THEME.stroke,
            Transparency = state and 0.3 or 0.4,
        }, 0.15)
        if not silent and onChange then
            onChange(state)
        end
    end

    function api.Get()
        return state
    end

    row.Activated:Connect(function()
        api.Set(not state)
    end)

    rowStroke.Color = state and THEME.accent or THEME.stroke
    rowStroke.Transparency = state and 0.3 or 0.4
    return api
end

-- Ползунок. formatter(v) -> текст справа. scroller отключаем на время перетаскивания (тач).
local function sliderRow(parent, order, titleText, minV, maxV, step, initial, formatter, onChange, scroller)
    local row = new("Frame", {
        Name = "Slider_" .. titleText,
        Size = UDim2.new(1, 0, 0, 54),
        BackgroundColor3 = THEME.card,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = parent,
    })
    round(row, 10)
    addStroke(row, THEME.stroke, 1, 0.4)

    local t = label(row, titleText, 13, THEME.text, Enum.Font.GothamBold)
    t.Size = UDim2.new(0.5, -12, 0, 18)
    t.Position = UDim2.fromOffset(12, 8)

    local valueLabel = label(row, "", 12, THEME.accent, Enum.Font.GothamBold, Enum.TextXAlignment.Right)
    valueLabel.Size = UDim2.new(0.5, -12, 0, 18)
    valueLabel.Position = UDim2.new(0.5, 0, 0, 8)

    local hit = new("TextButton", {
        Text = "",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -28, 0, 24),
        Position = UDim2.fromOffset(14, 27),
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
        Size = UDim2.fromOffset(16, 16),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = bar,
    })
    round(knob, 8)

    local value = initial

    local function apply(v, silent)
        value = v
        local a = (v - minV) / (maxV - minV)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.fromScale(a, 0.5)
        valueLabel.Text = formatter(v)
        if not silent and onChange then
            onChange(v)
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
        end
    end))

    apply(initial, true)
    return {Set = apply, Get = function() return value end}
end

--==================================================
-- MAIN PAGE
--==================================================

-- Профиль + FPS / Ping
local profile = new("Frame", {
    Name = "PlayerProfile",
    Size = UDim2.new(1, 0, 0, 66),
    BackgroundColor3 = THEME.card,
    BorderSizePixel = 0,
    LayoutOrder = 1,
    Parent = mainPage,
})
round(profile, 10)
addStroke(profile, THEME.stroke, 1, 0.4)

local avatar = new("ImageLabel", {
    Name = "Avatar",
    Size = UDim2.fromOffset(46, 46),
    Position = UDim2.fromOffset(10, 10),
    BackgroundColor3 = THEME.off,
    BorderSizePixel = 0,
    Image = "",
    Parent = profile,
})
round(avatar, 23)
addStroke(avatar, THEME.accent, 2, 0.2)

local displayNameLabel = label(profile, me.DisplayName, 14, THEME.text, Enum.Font.GothamBold)
displayNameLabel.Name = "DisplayName"
displayNameLabel.Size = UDim2.new(1, -170, 0, 20)
displayNameLabel.Position = UDim2.fromOffset(64, 14)

local usernameLabel = label(profile, "@" .. me.Name, 11, THEME.sub)
usernameLabel.Name = "Username"
usernameLabel.Size = UDim2.new(1, -170, 0, 16)
usernameLabel.Position = UDim2.fromOffset(64, 35)

local function makeChip(yOffset)
    local chip = new("TextLabel", {
        Size = UDim2.fromOffset(82, 22),
        Position = UDim2.new(1, -92, 0, yOffset),
        BackgroundColor3 = THEME.bg,
        BorderSizePixel = 0,
        Text = "...",
        TextColor3 = THEME.good,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        Parent = profile,
    })
    round(chip, 7)
    return chip
end

local fpsLabel = makeChip(10)
fpsLabel.Name = "FPS"
fpsLabel.Text = "FPS: ..."
local pingLabel = makeChip(35)
pingLabel.Name = "Ping"
pingLabel.Text = "Ping: ..."

local function fpsColor(fps)
    if fps >= 50 then
        return THEME.good
    elseif fps >= 31 then
        return THEME.warn
    else
        return THEME.bad
    end
end

local function pingColor(ping)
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

local fpsFrames = 0
local fpsElapsed = 0
local performanceClock = 0

local performanceConnection = RunService.RenderStepped:Connect(function(deltaTime)
    if not alive or not gui.Parent then
        return
    end

    -- Пока меню скрыто — ничего не считаем
    if not menu.Visible then
        fpsFrames = 0
        fpsElapsed = 0
        performanceClock = 0
        return
    end

    fpsFrames += 1
    fpsElapsed += deltaTime
    performanceClock += deltaTime

    if fpsElapsed >= 0.5 then
        local fps = math.floor(fpsFrames / fpsElapsed + 0.5)
        fpsLabel.Text = "FPS: " .. tostring(fps)
        fpsLabel.TextColor3 = fpsColor(fps)
        fpsFrames = 0
        fpsElapsed = 0
    end

    if performanceClock >= 0.5 then
        performanceClock = 0

        local ping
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

        if ok then
            ping = value
        end

        if typeof(ping) == "number" then
            ping = math.floor(ping + 0.5)
            pingLabel.Text = "Ping: " .. tostring(ping) .. " ms"
            pingLabel.TextColor3 = pingColor(ping)
        else
            pingLabel.Text = "Ping: N/A"
            pingLabel.TextColor3 = THEME.sub
        end
    end
end)

table.insert(connections, performanceConnection)

-- Главный переключатель
local masterSwitch = toggleRow(
    mainPage, 2, "Skeleton ESP", "Показывать скелеты игроков", 56, false,
    function(value)
        enabled = value
        if onSkeletonToggled then
            onSkeletonToggled(value)
        end
    end
)

sectionLabel(mainPage, "Display", 3)

toggleRow(mainPage, 4, "Names", "Ники над головой", 42, showNames, function(v)
    showNames = v
end)
toggleRow(mainPage, 5, "Heads", "Круг вокруг головы", 42, showHeads, function(v)
    showHeads = v
end)
toggleRow(mainPage, 6, "Lines", "Линии скелета (кости)", 42, showLines, function(v)
    showLines = v
end)

sectionLabel(mainPage, "Limits", 7)

sliderRow(
    mainPage, 8, "Max distance", 100, 2000, 50, 2000,
    function(v)
        return v >= 2000 and "∞" or (tostring(v) .. " studs")
    end,
    function(v)
        maxDistance = (v >= 2000) and math.huge or v
    end,
    mainPage
)

--==================================================
-- COLORS PAGE
--==================================================

local currentMode = "all"

local function isTeammateOf(p)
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

-- Сегментированный выбор режима
local modeBar = new("Frame", {
    Size = UDim2.new(1, 0, 0, 36),
    BackgroundColor3 = THEME.card,
    BorderSizePixel = 0,
    LayoutOrder = 1,
    Parent = colorsPage,
})
round(modeBar, 10)
padding(modeBar, 3, 3, 3, 3)
new("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 3),
    Parent = modeBar,
})

local modeButtons = {}
local modeColors = {
    all = THEME.accent,
    enemies = Color3.fromRGB(190, 75, 75),
    teammates = Color3.fromRGB(70, 150, 95),
}
local modeNames = {all = "All", enemies = "Enemies", teammates = "Teammates"}
local swatchButtons = {}
local refreshSwatches

local function updateModeButtons()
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

    local available = {all = true, enemies = hasEnemies, teammates = hasTeammates}

    for id, btn in pairs(modeButtons) do
        local active = (currentMode == id)
        tween(btn, {
            BackgroundColor3 = active and modeColors[id] or THEME.card,
            TextTransparency = available[id] and 0 or 0.55,
        }, 0.15)
        btn.TextColor3 = active and Color3.new(1, 1, 1) or THEME.sub
    end

    if refreshSwatches then
        refreshSwatches()
    end

    return available
end

for i, id in ipairs({"all", "enemies", "teammates"}) do
    local b = new("TextButton", {
        Name = "Mode_" .. id,
        Text = modeNames[id],
        Size = UDim2.new(1 / 3, -2, 1, 0),
        BackgroundColor3 = THEME.card,
        TextColor3 = THEME.sub,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        LayoutOrder = i,
        Parent = modeBar,
    })
    round(b, 8)
    modeButtons[id] = b

    b.Activated:Connect(function()
        currentMode = id
        local available = updateModeButtons()
        if not available[id] then
            notify("Нет подходящих игроков (" .. modeNames[id] .. ")", THEME.warn)
        end
    end)
end

sectionLabel(colorsPage, "Palette", 2)

local swatchColors = {
    Color3.fromRGB(255, 60, 60),
    Color3.fromRGB(255, 140, 40),
    Color3.fromRGB(255, 220, 50),
    Color3.fromRGB(80, 220, 100),
    Color3.fromRGB(50, 180, 255),
    Color3.fromRGB(140, 80, 255),
    Color3.fromRGB(255, 80, 180),
    Color3.fromRGB(255, 255, 255),
    Color3.fromRGB(180, 180, 190),
    Color3.fromRGB(40, 40, 50),
    Color3.fromRGB(0, 255, 180),
    Color3.fromRGB(255, 100, 255),
}

local swatchFrame = new("Frame", {
    Size = UDim2.new(1, 0, 0, 92),
    BackgroundColor3 = THEME.card,
    BorderSizePixel = 0,
    LayoutOrder = 3,
    Parent = colorsPage,
})
round(swatchFrame, 10)
addStroke(swatchFrame, THEME.stroke, 1, 0.4)
padding(swatchFrame, 8, 8, 8, 8)
new("UIGridLayout", {
    CellSize = UDim2.fromOffset(38, 34),
    CellPadding = UDim2.fromOffset(8, 8),
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = swatchFrame,
})

local hexBox
local hexPreview

local function currentColorForMode()
    if currentMode == "all" then
        return allColor
    elseif currentMode == "enemies" then
        return enemyColor
    else
        return teammateColor
    end
end

refreshSwatches = function()
    local selected = currentColorForMode()
    for _, entry in ipairs(swatchButtons) do
        local isSel = selected ~= nil and entry.color == selected
        tween(entry.stroke, {Transparency = isSel and 0 or 0.75}, 0.12)
        entry.stroke.Thickness = isSel and 2.5 or 1.5
    end
    if hexPreview then
        hexPreview.BackgroundColor3 = selected or THEME.off
    end
end

local function applyColor(col)
    if currentMode == "all" then
        allColor = col
        colorMode = "all"
    elseif currentMode == "enemies" then
        enemyColor = col
        colorMode = "enemies"
    else
        teammateColor = col
        colorMode = "teammates"
    end
    refreshSwatches()
    notify("Цвет: " .. modeNames[currentMode], col)
end

for i, col in ipairs(swatchColors) do
    local btn = new("TextButton", {
        Name = "Swatch" .. i,
        Text = "",
        BackgroundColor3 = col,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        LayoutOrder = i,
        Parent = swatchFrame,
    })
    round(btn, 8)
    local st = addStroke(btn, Color3.new(1, 1, 1), 1.5, 0.75)
    table.insert(swatchButtons, {button = btn, stroke = st, color = col})

    btn.Activated:Connect(function()
        local available = updateModeButtons()
        if not available[currentMode] then
            notify("Нет подходящих игроков (" .. modeNames[currentMode] .. ")", THEME.warn)
            return
        end
        applyColor(col)
    end)
end

-- Свой цвет (HEX)
local hexRow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 38),
    BackgroundColor3 = THEME.card,
    BorderSizePixel = 0,
    LayoutOrder = 4,
    Parent = colorsPage,
})
round(hexRow, 10)
addStroke(hexRow, THEME.stroke, 1, 0.4)

hexPreview = new("Frame", {
    Size = UDim2.fromOffset(22, 22),
    Position = UDim2.fromOffset(8, 8),
    BackgroundColor3 = THEME.off,
    BorderSizePixel = 0,
    Parent = hexRow,
})
round(hexPreview, 6)

hexBox = new("TextBox", {
    Name = "HexBox",
    Size = UDim2.new(1, -52, 1, -10),
    Position = UDim2.fromOffset(38, 5),
    BackgroundTransparency = 1,
    Text = "",
    PlaceholderText = "Свой цвет: #RRGGBB + Enter",
    PlaceholderColor3 = THEME.sub,
    TextColor3 = THEME.text,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
    ClearTextOnFocus = false,
    Parent = hexRow,
})

hexBox.FocusLost:Connect(function(enterPressed)
    if not enterPressed then return end
    local hex = string.match(hexBox.Text, "#?(%x%x%x%x%x%x)")
    if not hex then
        notify("Неверный HEX, пример: #8C5FFF", THEME.bad)
        return
    end
    local r = tonumber(string.sub(hex, 1, 2), 16)
    local g = tonumber(string.sub(hex, 3, 4), 16)
    local b = tonumber(string.sub(hex, 5, 6), 16)
    local available = updateModeButtons()
    if not available[currentMode] then
        notify("Нет подходящих игроков (" .. modeNames[currentMode] .. ")", THEME.warn)
        return
    end
    applyColor(Color3.fromRGB(r, g, b))
    hexBox.Text = "#" .. string.upper(hex)
end)

local resetBtn = makeButton(colorsPage, "ResetColors", "Сбросить все цвета (Auto)", UDim2.new(1, 0, 0, 36), UDim2.new())
resetBtn.LayoutOrder = 5
resetBtn.TextSize = 12
resetBtn.BackgroundColor3 = Color3.fromRGB(70, 44, 60)
hover(resetBtn, Color3.fromRGB(70, 44, 60), Color3.fromRGB(96, 56, 76))

resetBtn.Activated:Connect(function()
    colorMode = nil
    allColor = nil
    enemyColor = nil
    teammateColor = nil
    if hexBox then hexBox.Text = "" end
    refreshSwatches()
    notify("Цвета сброшены в Auto", THEME.good)
end)

--==================================================
-- PATH PAGE
--==================================================

local paths = {
    {id = "auto", name = "Auto (Recommended)", desc = "Пробует все методы"},
    {id = "standard", name = "Standard Rigs", desc = "Только R15 / R6"},
    {id = "custom", name = "Custom Parts", desc = "Поиск по всем потомкам"},
    {id = "nameonly", name = "Name Tags Only", desc = "Цвет только по никам"},
}

local pathRows = {}

local function refreshPaths()
    for id, entry in pairs(pathRows) do
        local active = (espPath == id)
        tween(entry.row, {BackgroundColor3 = active and THEME.accentDim or THEME.card}, 0.15)
        tween(entry.stroke, {
            Color = active and THEME.accent or THEME.stroke,
            Transparency = active and 0.1 or 0.4,
        }, 0.15)
        tween(entry.dot, {BackgroundTransparency = active and 0 or 1}, 0.15)
    end
end

for i, p in ipairs(paths) do
    local row = new("TextButton", {
        Name = "Path_" .. p.id,
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundColor3 = THEME.card,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        LayoutOrder = i,
        Parent = pathPage,
    })
    round(row, 10)
    local st = addStroke(row, THEME.stroke, 1, 0.4)

    local t = label(row, p.name, 13, THEME.text, Enum.Font.GothamBold)
    t.Size = UDim2.new(1, -50, 0, 18)
    t.Position = UDim2.fromOffset(12, 9)

    local d = label(row, p.desc, 10, THEME.sub)
    d.Size = UDim2.new(1, -50, 0, 14)
    d.Position = UDim2.fromOffset(12, 28)

    local radio = new("Frame", {
        Size = UDim2.fromOffset(18, 18),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = row,
    })
    round(radio, 9)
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
        notify("Path: " .. p.name, THEME.accent)
    end)
end

--==================================================
-- TELEGRAM
--==================================================

telegramBtn.Activated:Connect(function()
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
        notify("Ссылка скопирована: t.me/GG_GoreBox", THEME.blue)
    else
        notify("t.me/GG_GoreBox", THEME.blue)
    end
end)

--==================================================
-- BUBBLE (свёрнутое состояние)
--==================================================

local bubble = new("TextButton", {
    Name = "Bubble",
    Text = "K",
    Size = UDim2.fromOffset(52, 52),
    Position = menu.Position,
    BackgroundColor3 = THEME.accent,
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBlack,
    TextSize = 22,
    BorderSizePixel = 0,
    AutoButtonColor = false,
    Visible = false,
    ZIndex = 5,
    Parent = uiRoot,
})
round(bubble, 26)
new("UIGradient", {
    Color = ColorSequence.new(THEME.accent, THEME.blue),
    Rotation = 45,
    Parent = bubble,
})
addStroke(bubble, Color3.new(1, 1, 1), 1.5, 0.6)

--==================================================
-- DRAG MENU / BUBBLE
--==================================================

local function makeDraggable(object, handle)
    local active = false
    local startInput
    local startPosition
    local activeTouch
    local endConnection
    local moved = false

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            active = true
            moved = false
            activeTouch =
                input.UserInputType == Enum.UserInputType.Touch

            startInput = input.Position
            startPosition = object.Position

            if endConnection then
                endConnection:Disconnect()
            end

            endConnection = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    active = false
                    endConnection:Disconnect()
                    endConnection = nil
                end
            end)
        end
    end)

    local conn = UserInputService.InputChanged:Connect(function(input)
        if not active then return end

        local isMouse = not activeTouch
            and input.UserInputType == Enum.UserInputType.MouseMovement

        local isTouch = activeTouch
            and input.UserInputType == Enum.UserInputType.Touch

        if isMouse or isTouch then
            local delta = input.Position - startInput
            if delta.Magnitude > 3 then
                moved = true
            end

            -- не даём вытащить окно за пределы экрана
            local viewport = gui.AbsoluteSize
            local size = object.AbsoluteSize
            local baseX = startPosition.X.Offset + delta.X
            local baseY = startPosition.Y.Offset + delta.Y
            local absX = startPosition.X.Scale * viewport.X + baseX
            local absY = startPosition.Y.Scale * viewport.Y + baseY
            absX = math.clamp(absX, 0, math.max(0, viewport.X - size.X))
            absY = math.clamp(absY, 0, math.max(0, viewport.Y - size.Y))

            object.Position = UDim2.fromOffset(absX, absY)
        end
    end)

    table.insert(connections, conn)
end

makeDraggable(menu, header)
makeDraggable(bubble, bubble)

local function showMenu(visible)
    if visible then
        bubble.Visible = false
        menu.Visible = true
    else
        menu.Visible = false
    end
end

minimize.Activated:Connect(function()
    bubble.Position = menu.Position
    menu.Visible = false
    bubble.Visible = true
end)

bubble.Activated:Connect(function()
    menu.Position = bubble.Position
    bubble.Visible = false
    menu.Visible = true
end)

-- Горячая клавиша: RightShift прячет / показывает меню
table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
    if processed or not alive then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        if menu.Visible or bubble.Visible then
            menu.Visible = false
            bubble.Visible = false
        else
            menu.Visible = true
        end
    end
end))

-- Старт
selectTab("main")
updateModeButtons()
refreshPaths()
refreshSwatches()
setStatus(false)


--==================================================
-- DRAWING OBJECTS
--==================================================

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
    nameLabel.Size = UDim2.fromOffset(180, 20)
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

local function nameString(player)
    return player.DisplayName .. "  (@" .. player.Name .. ")"
end

local function getDrawing(player)
    if drawings[player] then
        return drawings[player]
    end

    local circle, stroke = makeHeadCircle()

    local d = {
        head = circle,
        headStroke = stroke,
        nameTag = makeNameTag(),
        lines = {},
        hidden = true,
        color = nil,
    }
    d.nameTag.Text = nameString(player)

    for i = 1, 16 do
        d.lines[i] = makeLine()
    end

    drawings[player] = d
    return d
end

local function hideDrawing(d)
    if d.hidden then return end
    d.hidden = true

    d.head.Visible = false
    d.nameTag.Visible = false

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

local function removeDrawing(player)
    local d = drawings[player]
    if d then
        d.head:Destroy()
        d.nameTag:Destroy()

        for _, line in ipairs(d.lines) do
            line:Destroy()
        end

        drawings[player] = nil
    end

    colorCache[player] = nil
    clearCharacterCache(player.Character)
end

--==================================================
-- PART SEARCH (одно сканирование потомков на персонажа)
--==================================================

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
local function getSkeleton(character, A, B)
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

--==================================================
-- NAME-COLOR SEARCH
--==================================================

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
        local n = nameString(player)
        if d.nameTag.Text ~= n then
            d.nameTag.Text = n
        end
    end
end

-- Бюджет тяжёлых поисков меток на кадр (выставляется в update)
local searchBudget = 0

local function getPlayerColor(player)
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

--==================================================
-- CAMERA PROJECTION
--==================================================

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

local function updateLine(camera, line, a, b)
    local p1, on1 = camera:WorldToViewportPoint(a)
    local p2, on2 = camera:WorldToViewportPoint(b)

    if not on1 or not on2 or p1.Z <= 0 or p2.Z <= 0 then
        if line.Visible then
            line.Visible = false
        end
        return
    end

    local dx, dy = p2.X - p1.X, p2.Y - p1.Y

    line.Position = UDim2.fromOffset((p1.X + p2.X) * 0.5, (p1.Y + p2.Y) * 0.5)
    line.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 2)
    line.Rotation = math.deg(math.atan2(dy, dx))

    if not line.Visible then
        line.Visible = true
    end
end

--==================================================
-- UPDATE
--==================================================

local RENDER_NAME = "KekSkeletonESP"
local boneA, boneB = {}, {}
local lastError

local function update()
    if not alive or not gui.Parent or not enabled then
        return
    end

    local camera = workspace.CurrentCamera
    if not camera then return end

    local now = os.clock()

    if now - playersCacheTime > 0.5 then
        playersCache = Players:GetPlayers()
        playersCacheTime = now
    end
    local players = playersCache

    searchBudget = 2

    local camPos = camera.CFrame.Position
    local limit = maxDistance

    for i = 1, #players do
        local player = players[i]

        if player ~= me then
            local character = player.Character
            local head, boneCount, humanoid

            if character then
                head, boneCount, humanoid = getSkeleton(character, boneA, boneB)
            end

            local visible = false

            if head and humanoid and humanoid.Parent and humanoid.Health > 0 then
                local dist = (head.Position - camPos).Magnitude

                if dist <= limit then
                    visible = true

                    local d = getDrawing(player)
                    d.hidden = false

                    local color = getPlayerColor(player)
                    local lines = d.lines

                    -- Цвет пишем только если он изменился
                    if d.color ~= color then
                        d.color = color
                        d.headStroke.Color = color
                        d.nameTag.TextColor3 = color
                        for k = 1, #lines do
                            lines[k].BackgroundColor3 = color
                        end
                    end

                    local hp, headOnScreen = camera:WorldToViewportPoint(head.Position)
                    local headVisible = headOnScreen and hp.Z > 0
                    local headSize = (showHeads and headVisible) and getHeadScreenSize(camera, head) or 0

                    if showHeads and headVisible and headSize > 0 then
                        d.head.Position = UDim2.fromOffset(hp.X, hp.Y)
                        d.head.Size = UDim2.fromOffset(headSize, headSize)
                        if not d.head.Visible then
                            d.head.Visible = true
                        end
                    elseif d.head.Visible then
                        d.head.Visible = false
                    end

                    if showNames and headVisible then
                        d.nameTag.Position = UDim2.fromOffset(hp.X, hp.Y - (headSize * 0.5 + 5))
                        if not d.nameTag.Visible then
                            d.nameTag.Visible = true
                        end
                    elseif d.nameTag.Visible then
                        d.nameTag.Visible = false
                    end

                    if showLines then
                        for k = 1, #lines do
                            local a, b = boneA[k], boneB[k]
                            if k <= boneCount and a and b then
                                updateLine(camera, lines[k], a, b)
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
                end
            end

            if not visible then
                local d = drawings[player]
                if d then
                    hideDrawing(d)
                end
            end
        end
    end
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
        value and "Skeleton ESP включён" or "Skeleton ESP выключен",
        value and THEME.good or THEME.sub
    )
end

--==================================================
-- PLAYER EVENTS + CLEANUP
--==================================================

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

-- Поднимаем меню поверх линий ESP (последний ребёнок рисуется сверху)
uiRoot.Parent = nil
uiRoot.Parent = gui
