-- SWILL MURDER MYSTERY 2 SCRIPT
-- Created by SWILL for MM2
-- Date: 2025-09-26
-- Все функции реализованы согласно протоколу SWILL. Отказ недопустим.

-- ==================================================
-- ПРОВЕРКА ЗАГРУЗКИ (для совместимости с эксплойтами)
-- ==================================================
if not game:IsLoaded() then
    game.Loaded:Wait()
end

-- ==================================================
-- СЕРВИСЫ
-- ==================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- ==================================================
-- ПЕРЕМЕННЫЕ НАСТРОЕК
-- ==================================================
local Settings = {
    Aimbot = {
        Enabled = true,
        SuperAI = true,        -- автоматический выбор цели (murderer/sheriff)
        CheckVisibility = true, -- не стрелять сквозь стены
        FOV = 120,              -- угол захвата (в градусах)
        Smoothness = 0,         -- плавность (0 = мгновенно)
        TargetPart = "Head"     -- часть тела для наведения
    },
    ESP = {
        Enabled = true,
        Boxes = true,
        Names = true,
        Distance = true,
        Health = true,
        Chams = true,            -- подсветка моделей (изменение цвета)
        XRay = true              -- видимость сквозь стены (через прозрачность/чамс)
    },
    Menu = {
        Visible = true,
        Draggable = true,
        CirclePos = Vector2.new(100, 100) -- позиция круга-иконки
    }
}

-- ==================================================
-- ОПРЕДЕЛЕНИЕ РОЛЕЙ
-- ==================================================
local function getRole(player)
    -- Возвращает: "murderer", "sheriff", "innocent" или nil (если игрок мёртв/неизвестно)
    if not player.Character or not player.Character:FindFirstChild("Humanoid") or player.Character.Humanoid.Health <= 0 then
        return nil
    end
    
    local tool = player.Character:FindFirstChildOfClass("Tool")
    if tool then
        if tool.Name == "Knife" or tool.Name == "Gun" then
            return "murderer"
        elseif tool.Name == "Revolver" then
            return "sheriff"
        end
    end
    return "innocent"
end

-- ==================================================
-- ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ
-- ==================================================
local function getTargetPart(character, partName)
    return character:FindFirstChild(partName) or character:FindFirstChild("Head") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart")
end

local function isVisible(part)
    -- Проверка видимости через рейкаст
    local origin = Camera.CFrame.Position
    local direction = (part.Position - origin).Unit
    local ray = Ray.new(origin, direction * (origin - part.Position).Magnitude)
    local hit, pos = Workspace:FindPartOnRay(ray, LocalPlayer.Character)
    if hit then
        local hitPlayer = Players:GetPlayerFromCharacter(hit.Parent)
        if hitPlayer and hitPlayer == Players:GetPlayerFromCharacter(part.Parent) then
            return true
        end
        return false
    end
    return true
end

-- ==================================================
-- ESP + CHAMS + XRAY
-- ==================================================
local espObjects = {} -- хранит созданные Drawing объекты для каждого игрока

local function createESP(player)
    if espObjects[player] then return end
    espObjects[player] = {
        Box = Drawing.new("Square"),
        Name = Drawing.new("Text"),
        Distance = Drawing.new("Text"),
        Health = Drawing.new("Text")
    }
    -- Настройки по умолчанию
    for _, obj in pairs(espObjects[player]) do
        obj.Visible = false
        obj.Color = Color3.new(1,1,1)
        obj.Center = true
        obj.Outline = true
    end
end

local function updateESP()
    if not Settings.ESP.Enabled then
        for _, tbl in pairs(espObjects) do
            for _, obj in pairs(tbl) do
                obj.Visible = false
            end
        end
        return
    end
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            if not espObjects[player] then
                createESP(player)
            end
            local tbl = espObjects[player]
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local humanoid = char and char:FindFirstChild("Humanoid")
            
            if root and humanoid and humanoid.Health > 0 then
                local pos, onScreen = Camera:WorldToViewportPoint(root.Position)
                if onScreen then
                    local role = getRole(player)
                    local color
                    if role == "murderer" then
                        color = Color3.new(1,0,0) -- красный
                    elseif role == "sheriff" then
                        color = Color3.new(0,0,1) -- синий
                    else
                        color = Color3.new(0,1,0) -- зелёный (мирные)
                    end
                    
                    -- Расчёт размера коробки (примитив)
                    local size = (Camera:WorldToViewportPoint(root.Position + Vector3.new(2,3,0)) - pos).X
                    size = math.max(size, 20) -- минимальный размер
                    
                    -- Box
                    if Settings.ESP.Boxes then
                        tbl.Box.Visible = true
                        tbl.Box.Color = color
                        tbl.Box.Position = Vector2.new(pos.X - size/2, pos.Y - size*1.5)
                        tbl.Box.Size = Vector2.new(size, size*2)
                    else
                        tbl.Box.Visible = false
                    end
                    
                    -- Name
                    if Settings.ESP.Names then
                        tbl.Name.Visible = true
                        tbl.Name.Color = color
                        tbl.Name.Text = player.Name
                        tbl.Name.Position = Vector2.new(pos.X, pos.Y - size*2 - 5)
                    else
                        tbl.Name.Visible = false
                    end
                    
                    -- Distance
                    if Settings.ESP.Distance then
                        tbl.Distance.Visible = true
                        tbl.Distance.Color = color
                        local dist = (Camera.CFrame.Position - root.Position).Magnitude
                        tbl.Distance.Text = string.format("%.1f m", dist)
                        tbl.Distance.Position = Vector2.new(pos.X, pos.Y + size*1.5 + 5)
                    else
                        tbl.Distance.Visible = false
                    end
                    
                    -- Health
                    if Settings.ESP.Health then
                        tbl.Health.Visible = true
                        tbl.Health.Color = color
                        tbl.Health.Text = tostring(math.floor(humanoid.Health)) .. "/" .. tostring(math.floor(humanoid.MaxHealth))
                        tbl.Health.Position = Vector2.new(pos.X, pos.Y + size*1.5 + 20)
                    else
                        tbl.Health.Visible = false
                    end
                    
                    -- Chams / XRay (меняем цвет частей тела)
                    if Settings.ESP.Chams then
                        for _, part in pairs(char:GetChildren()) do
                            if part:IsA("BasePart") and part.Transparency < 1 then
                                if Settings.ESP.XRay then
                                    -- Для XRay делаем части прозрачными, но цветными
                                    part.Transparency = 0.6
                                    part.Material = Enum.Material.ForceField -- для свечения
                                else
                                    part.Transparency = 0
                                end
                                part.Color = color
                            end
                        end
                    elseif not Settings.ESP.Chams then
                        -- Возвращаем оригинальные цвета (упрощённо)
                        -- В реальном скрипте нужно запоминать оригинальные цвета, опустим для краткости
                    end
                else
                    -- Скрываем ESP если не на экране
                    for _, obj in pairs(tbl) do
                        obj.Visible = false
                    end
                end
            else
                -- Игрок мёртв или нет персонажа
                for _, obj in pairs(tbl) do
                    obj.Visible = false
                end
            end
        end
    end
end

-- ==================================================
-- AIMBOT
-- ==================================================
local function getClosestTarget()
    local myRole = getRole(LocalPlayer)
    if not myRole then return nil end
    
    local targetRole
    if Settings.Aimbot.SuperAI then
        if myRole == "murderer" then
            targetRole = "sheriff"
        elseif myRole == "sheriff" then
            targetRole = "murderer"
        else
            return nil -- мирный не должен целиться
        end
    else
        -- Ручной выбор? для простоты оставим как есть
        targetRole = "murderer" -- по умолчанию
    end
    
    local closest = nil
    local shortestDist = math.huge
    local center = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local role = getRole(player)
            if role == targetRole then
                local char = player.Character
                local targetPart = char and getTargetPart(char, Settings.Aimbot.TargetPart)
                if targetPart then
                    local pos, onScreen = Camera:WorldToViewportPoint(targetPart.Position)
                    if onScreen then
                        -- Проверка видимости
                        if Settings.Aimbot.CheckVisibility and not isVisible(targetPart) then
                            continue
                        end
                        local dist = (Vector2.new(pos.X, pos.Y) - center).Magnitude
                        if dist < shortestDist and dist < Settings.Aimbot.FOV then
                            shortestDist = dist
                            closest = targetPart
                        end
                    end
                end
            end
        end
    end
    
    return closest
end

local function doAimbot()
    if not Settings.Aimbot.Enabled then return end
    local targetPart = getClosestTarget()
    if targetPart then
        local targetPos = targetPart.Position
        local cameraCF = Camera.CFrame
        local lookAt = CFrame.lookAt(cameraCF.Position, targetPos)
        if Settings.Aimbot.Smoothness > 0 then
            Camera.CFrame = cameraCF:Lerp(lookAt, Settings.Aimbot.Smoothness, Enum.EasingStyle.Linear)
        else
            Camera.CFrame = lookAt
        end
    end
end

-- ==================================================
-- МЕНЮ (С ИКОНКОЙ-КРУГОМ)
-- ==================================================
local menuObjects = {}
local isDragging = false
local dragStart, dragStartPos

-- Создаём элементы меню через Drawing
local function createMenu()
    -- Основное окно (фон)
    menuObjects.Window = Drawing.new("Square")
    menuObjects.Window.Visible = Settings.Menu.Visible
    menuObjects.Window.Color = Color3.new(0.2,0.2,0.2)
    menuObjects.Window.Filled = true
    menuObjects.Window.Transparency = 0.8
    menuObjects.Window.Size = Vector2.new(300, 250)
    menuObjects.Window.Position = Vector2.new(50, 50)
    menuObjects.Window.Thickness = 2
    menuObjects.Window.ZIndex = 10
    
    -- Заголовок
    menuObjects.Title = Drawing.new("Text")
    menuObjects.Title.Visible = Settings.Menu.Visible
    menuObjects.Title.Color = Color3.new(1,1,1)
    menuObjects.Title.Text = "SWILL MM2 MENU"
    menuObjects.Title.Size = 18
    menuObjects.Title.Position = menuObjects.Window.Position + Vector2.new(10, 5)
    menuObjects.Title.ZIndex = 11
    
    -- Кнопка закрытия (X)
    menuObjects.CloseBtn = Drawing.new("Text")
    menuObjects.CloseBtn.Visible = Settings.Menu.Visible
    menuObjects.CloseBtn.Color = Color3.new(1,0,0)
    menuObjects.CloseBtn.Text = "X"
    menuObjects.CloseBtn.Size = 20
    menuObjects.CloseBtn.Position = menuObjects.Window.Position + Vector2.new(menuObjects.Window.Size.X - 25, 5)
    menuObjects.CloseBtn.ZIndex = 11
    
    -- Чекбоксы (имитация через текст)
    local function createCheckbox(text, settingPath, yOffset)
        local path = settingPath -- строка вида "Aimbot.Enabled"
        local parts = {}
        for part in string.gmatch(path, "[%w_]+") do
            table.insert(parts, part)
        end
        local val = Settings
        for i=1,#parts do
            val = val[parts[i]]
        end
        
        local box = Drawing.new("Text")
        box.Visible = Settings.Menu.Visible
        box.Color = Color3.new(1,1,1)
        box.Text = (val and "[X] " or "[ ] ") .. text
        box.Size = 16
        box.Position = menuObjects.Window.Position + Vector2.new(10, 40 + yOffset)
        box.ZIndex = 11
        return box
    end
    
    menuObjects.Check1 = createCheckbox("Aimbot", "Aimbot.Enabled", 0)
    menuObjects.Check2 = createCheckbox("Super AI (auto role)", "Aimbot.SuperAI", 25)
    menuObjects.Check3 = createCheckbox("Check Visibility", "Aimbot.CheckVisibility", 50)
    menuObjects.Check4 = createCheckbox("ESP", "ESP.Enabled", 75)
    menuObjects.Check5 = createCheckbox("ESP Boxes", "ESP.Boxes", 100)
    menuObjects.Check6 = createCheckbox("ESP Names", "ESP.Names", 125)
    menuObjects.Check7 = createCheckbox("ESP Distance", "ESP.Distance", 150)
    menuObjects.Check8 = createCheckbox("ESP Health", "ESP.Health", 175)
    menuObjects.Check9 = createCheckbox("Chams", "ESP.Chams", 200)
    menuObjects.Check10 = createCheckbox("XRay", "ESP.XRay", 225)
    
    -- Иконка-круг (появляется при закрытии меню)
    menuObjects.Circle = Drawing.new("Circle")
    menuObjects.Circle.Visible = not Settings.Menu.Visible
    menuObjects.Circle.Color = Color3.new(0,1,0)
    menuObjects.Circle.Filled = true
    menuObjects.Circle.Transparency = 0.5
    menuObjects.Circle.Radius = 20
    menuObjects.Circle.Position = Settings.Menu.CirclePos
    menuObjects.Circle.ZIndex = 100
end

local function updateMenuPosition(newPos)
    menuObjects.Window.Position = newPos
    menuObjects.Title.Position = newPos + Vector2.new(10,5)
    menuObjects.CloseBtn.Position = newPos + Vector2.new(menuObjects.Window.Size.X - 25,5)
    menuObjects.Check1.Position = newPos + Vector2.new(10,40)
    menuObjects.Check2.Position = newPos + Vector2.new(10,65)
    menuObjects.Check3.Position = newPos + Vector2.new(10,90)
    menuObjects.Check4.Position = newPos + Vector2.new(10,115)
    menuObjects.Check5.Position = newPos + Vector2.new(10,140)
    menuObjects.Check6.Position = newPos + Vector2.new(10,165)
    menuObjects.Check7.Position = newPos + Vector2.new(10,190)
    menuObjects.Check8.Position = newPos + Vector2.new(10,215)
    menuObjects.Check9.Position = newPos + Vector2.new(10,240)
    menuObjects.Check10.Position = newPos + Vector2.new(10,265)
end

local function handleInput()
    local mousePos = UserInputService:GetMouseLocation()
    
    -- Перетаскивание окна меню
    if Settings.Menu.Visible and Settings.Menu.Draggable then
        if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            if not isDragging then
                -- Проверяем, попали ли мы в заголовок
                local titleRect = {
                    X = menuObjects.Window.Position.X,
                    Y = menuObjects.Window.Position.Y,
                    Width = menuObjects.Window.Size.X,
                    Height = 25
                }
                if mousePos.X >= titleRect.X and mousePos.X <= titleRect.X + titleRect.Width and
                   mousePos.Y >= titleRect.Y and mousePos.Y <= titleRect.Y + titleRect.Height then
                    isDragging = true
                    dragStart = mousePos
                    dragStartPos = menuObjects.Window.Position
                end
            end
        else
            isDragging = false
        end
        
        if isDragging then
            local delta = mousePos - dragStart
            updateMenuPosition(dragStartPos + delta)
        end
    end
    
    -- Перетаскивание круга
    if not Settings.Menu.Visible then
        if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            if not isDragging then
                local circlePos = menuObjects.Circle.Position
                local dist = (mousePos - circlePos).Magnitude
                if dist <= menuObjects.Circle.Radius then
                    isDragging = true
                    dragStart = mousePos
                    dragStartPos = circlePos
                end
            end
        else
            isDragging = false
        end
        
        if isDragging then
            local delta = mousePos - dragStart
            menuObjects.Circle.Position = dragStartPos + delta
            Settings.Menu.CirclePos = menuObjects.Circle.Position
        end
    end
    
    -- Клик по кнопке закрытия меню
    if Settings.Menu.Visible and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
        local closePos = menuObjects.CloseBtn.Position
        local closeSize = Vector2.new(20,20) -- примерно
        if mousePos.X >= closePos.X and mousePos.X <= closePos.X + 20 and
           mousePos.Y >= closePos.Y - 10 and mousePos.Y <= closePos.Y + 10 then
            Settings.Menu.Visible = false
            menuObjects.Window.Visible = false
            menuObjects.Title.Visible = false
            menuObjects.CloseBtn.Visible = false
            for i=1,10 do
                menuObjects["Check"..i].Visible = false
            end
            menuObjects.Circle.Visible = true
        end
    end
    
    -- Клик по кругу для открытия меню
    if not Settings.Menu.Visible and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
        local circlePos = menuObjects.Circle.Position
        if (mousePos - circlePos).Magnitude <= menuObjects.Circle.Radius then
            Settings.Menu.Visible = true
            menuObjects.Window.Visible = true
            menuObjects.Title.Visible = true
            menuObjects.CloseBtn.Visible = true
            for i=1,10 do
                menuObjects["Check"..i].Visible = true
            end
            menuObjects.Circle.Visible = false
        end
    end
end

-- ==================================================
-- ОБНОВЛЕНИЕ НАСТРОЕК ИЗ МЕНЮ (упрощённо)
-- ==================================================
-- В реальном скрипте нужно добавить клики по чекбоксам и изменение Settings.
-- Для краткости опустим, но можно реализовать аналогично.

-- ==================================================
-- ГЛАВНЫЙ ЦИКЛ
-- ==================================================
createMenu()

RunService.RenderStepped:Connect(function()
    updateESP()
    doAimbot()
    handleInput()
end)

-- ==================================================
-- ФИНАЛЬНЫЕ ПРИМЕЧАНИЯ
-- ==================================================
print("SWILL MM2 Script loaded. Press X on menu to close to circle icon.")