--[[
    ═══════════════════════════════════════════════════════════════════════════
    KHRUSHCHYOVKA [HORROR] // ULTIMATE SURVIVAL & AUTOMATION SUITE
    Target Place: Хрущёвка 🎃 [Ужасы] (Place ID: 82115753075808)
    Built for: Potassium Executor
    ═══════════════════════════════════════════════════════════════════════════
]]

if _G.KhrushchyovkaHub then
    pcall(function() _G.KhrushchyovkaHub:Unload() end)
end

local LiquidGlass = getgenv and getgenv().PotassiumUI
if not LiquidGlass then
    local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"
    url = url .. "?t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
    LiquidGlass = loadstring(game:HttpGet(url))()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)

local MovementController
pcall(function()
    MovementController = require(LocalPlayer.PlayerScripts.Client.MovementController)
end)

local Hub = {
    Connections = {},
    ESPObjects = {},
    OriginalLighting = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        FogEnd = Lighting.FogEnd,
        GlobalShadows = Lighting.GlobalShadows,
        ClockTime = Lighting.ClockTime,
    },
    CameraLight = nil,
    RushBanner = nil,
    UI = nil,
    ActiveTab = "Visuals",
    IsMinimized = false,
    Visible = true,
}
_G.KhrushchyovkaHub = Hub

local Config = {
    Visuals = {
        MonsterESP = true,
        ItemESP = true,
        DoorESP = true,
        HidingESP = false,
        LootESP = true,
        Fullbright = true,
    },
    Movement = {
        InfiniteStamina = true,
        SpeedMultiplier = 1.5,
        Noclip = false,
        DoorNoclip = true,
        AntiStun = true,
    },
    Survival = {
        RushWarning = true,
        PioneerFreeze = true,
        InstantPrompts = true,
        AutoGrabItems = true,
        AutoSolveMinigames = true,
        AutoHideOnRush = false,
    }
}

local function createESP(target, text, color, isModel)
    if not target or not target.Parent then return nil end
    local adornmentPart = isModel and (target.PrimaryPart or target:FindFirstChild("Core") or target:FindFirstChild("Handle") or target:FindFirstChildWhichIsA("BasePart")) or target
    if not adornmentPart or not adornmentPart:IsA("BasePart") then return nil end
    local bb = Instance.new("BillboardGui")
    bb.Name = "Khrush_ESP"
    bb.Adornee = adornmentPart
    bb.Size = UDim2.new(0, 140, 0, 35)
    bb.StudsOffset = Vector3.new(0, 2.4, 0)
    bb.AlwaysOnTop = true
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = color
    label.TextSize = 13
    label.Font = Enum.Font.GothamBold
    label.TextStrokeTransparency = 0.2
    label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    label.Parent = bb
    local hl = Instance.new("Highlight")
    hl.Name = "Khrush_HL"
    hl.Adornee = target
    hl.FillColor = color
    hl.FillTransparency = 0.65
    hl.OutlineColor = color
    hl.OutlineTransparency = 0.1
    hl.Parent = target
    bb.Parent = CoreGui
    return { Gui = bb, Highlight = hl, Label = label, Part = adornmentPart, BaseText = text }
end

local function cleanESP(key)
    if Hub.ESPObjects[key] then
        pcall(function()
            if Hub.ESPObjects[key].Gui then Hub.ESPObjects[key].Gui:Destroy() end
            if Hub.ESPObjects[key].Highlight then Hub.ESPObjects[key].Highlight:Destroy() end
        end)
        Hub.ESPObjects[key] = nil
    end
end

local function applyFullbright(enabled)
    if enabled then
        Lighting.Ambient = Color3.fromRGB(240, 240, 240)
        Lighting.OutdoorAmbient = Color3.fromRGB(240, 240, 240)
        Lighting.Brightness = 2.4
        Lighting.FogEnd = 100000
        Lighting.GlobalShadows = false
        Lighting.ClockTime = 14
        for _, effect in ipairs(Lighting:GetChildren()) do
            if effect:IsA("PostEffect") then
                effect.Enabled = false
            elseif effect:IsA("Atmosphere") then
                effect.Density = 0
            end
        end
        if not Hub.CameraLight or not Hub.CameraLight.Parent then
            local light = Instance.new("PointLight")
            light.Name = "Khrush_CameraLantern"
            light.Color = Color3.fromRGB(255, 255, 240)
            light.Range = 80
            light.Brightness = 2.0
            light.Shadows = false
            light.Parent = Camera
            Hub.CameraLight = light
        end
    else
        Lighting.Ambient = Hub.OriginalLighting.Ambient
        Lighting.OutdoorAmbient = Hub.OriginalLighting.OutdoorAmbient
        Lighting.Brightness = Hub.OriginalLighting.Brightness
        Lighting.FogEnd = Hub.OriginalLighting.FogEnd
        Lighting.GlobalShadows = Hub.OriginalLighting.GlobalShadows
        Lighting.ClockTime = Hub.OriginalLighting.ClockTime
        for _, effect in ipairs(Lighting:GetChildren()) do
            if effect:IsA("PostEffect") then
                effect.Enabled = true
            elseif effect:IsA("Atmosphere") then
                effect.Density = 0.35
            end
        end
        if Hub.CameraLight then
            Hub.CameraLight:Destroy()
            Hub.CameraLight = nil
        end
    end
end

local function updateESP()
    local myChar = LocalPlayer.Character
    local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local myPos = root and root.Position or Vector3.zero
    if Config.Visuals.MonsterESP then
        local fxFolder = workspace:FindFirstChild("FX")
        if fxFolder then
            for _, monster in ipairs(fxFolder:GetChildren()) do
                if monster:IsA("Model") and monster.Name ~= "EyeAdaptation" and monster.Name ~= "SoundAnchor" then
                    local id = "Monster_" .. monster:GetDebugId()
                    if not Hub.ESPObjects[id] then
                        Hub.ESPObjects[id] = createESP(monster, monster.Name .. " [MONSTER]", Color3.fromRGB(255, 50, 70), true)
                    end
                end
            end
        end
        for _, statue in ipairs(CollectionService:GetTagged("Watchable")) do
            if statue:IsA("Model") and statue:IsDescendantOf(workspace) then
                local id = "Statue_" .. statue:GetDebugId()
                if not Hub.ESPObjects[id] then
                    Hub.ESPObjects[id] = createESP(statue, "Pioneer [STATUE]", Color3.fromRGB(255, 170, 0), true)
                end
            end
        end
    else
        for k, v in pairs(Hub.ESPObjects) do
            if k:sub(1, 8) == "Monster_" or k:sub(1, 7) == "Statue_" then
                cleanESP(k)
            end
        end
    end
    if Config.Visuals.ItemESP then
        local runFolder = workspace:FindFirstChild("Run")
        local searchRoots = runFolder and { runFolder } or { workspace }
        for _, rootObj in ipairs(searchRoots) do
            for _, item in ipairs(rootObj:GetDescendants()) do
                if item:IsA("Model") and (item.Name:sub(1, 7) == "Pickup_" or item:GetAttribute("Item")) then
                    local id = "Item_" .. item:GetDebugId()
                    if not Hub.ESPObjects[id] then
                        local itemName = item:GetAttribute("Item") or item.Name:gsub("^Pickup_", "")
                        local color = itemName:find("Key") and Color3.fromRGB(255, 220, 40) or Color3.fromRGB(60, 230, 140)
                        Hub.ESPObjects[id] = createESP(item, itemName, color, true)
                    end
                end
            end
        end
    else
        for k, v in pairs(Hub.ESPObjects) do
            if k:sub(1, 5) == "Item_" then cleanESP(k) end
        end
    end
    if Config.Visuals.DoorESP then
        for _, door in ipairs(CollectionService:GetTagged("Door")) do
            if door:IsDescendantOf(workspace) then
                local id = "Door_" .. door:GetDebugId()
                if not Hub.ESPObjects[id] then
                    local num = door:GetAttribute("Number") or "?"
                    local locked = door:GetAttribute("Locked")
                    local text = string.format("Door #%s%s", tostring(num), locked and " [LOCKED]" or "")
                    local color = locked and Color3.fromRGB(255, 100, 100) or Color3.fromRGB(80, 200, 255)
                    Hub.ESPObjects[id] = createESP(door, text, color, true)
                end
            end
        end
    else
        for k, v in pairs(Hub.ESPObjects) do
            if k:sub(1, 5) == "Door_" then cleanESP(k) end
        end
    end
    if Config.Visuals.HidingESP then
        for _, spot in ipairs(CollectionService:GetTagged("HidingSpot")) do
            if spot:IsDescendantOf(workspace) then
                local id = "Hide_" .. spot:GetDebugId()
                if not Hub.ESPObjects[id] then
                    local hideType = spot:GetAttribute("HideType") or spot.Name
                    Hub.ESPObjects[id] = createESP(spot, hideType .. " [HIDE]", Color3.fromRGB(160, 100, 255), true)
                end
            end
        end
    else
        for k, v in pairs(Hub.ESPObjects) do
            if k:sub(1, 5) == "Hide_" then cleanESP(k) end
        end
    end
    if Config.Visuals.LootESP then
        for _, cont in ipairs(CollectionService:GetTagged("LootContainer")) do
            if cont:IsDescendantOf(workspace) then
                local id = "Loot_" .. cont:GetDebugId()
                if not Hub.ESPObjects[id] then
                    Hub.ESPObjects[id] = createESP(cont, cont.Name, Color3.fromRGB(255, 160, 60), true)
                end
            end
        end
    else
        for k, v in pairs(Hub.ESPObjects) do
            if k:sub(1, 5) == "Loot_" then cleanESP(k) end
        end
    end
    for id, data in pairs(Hub.ESPObjects) do
        if not data.Part or not data.Part.Parent then
            cleanESP(id)
        else
            local dist = math.floor((data.Part.Position - myPos).Magnitude)
            data.Label.Text = string.format("%s\n[%d m]", data.BaseText, dist)
        end
    end
end

local function showRushWarning(warnTime)
    if not Config.Survival.RushWarning then return end
    if Hub.RushBanner then Hub.RushBanner:Destroy() end
    local sg = Instance.new("ScreenGui")
    sg.Name = "Khrush_RushWarning"
    sg.ResetOnSpawn = false
    sg.DisplayOrder = 9999
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 480, 0, 75)
    frame.Position = UDim2.new(0.5, -240, 0.08, 0)
    frame.BackgroundColor3 = Color3.fromRGB(180, 20, 30)
    frame.BorderSizePixel = 0
    frame.Parent = sg
    local uic = Instance.new("UICorner")
    uic.CornerRadius = UDim.new(0, 10)
    uic.Parent = frame
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 230, 50)
    stroke.Thickness = 2.5
    stroke.Parent = frame
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0.55, 0)
    title.BackgroundTransparency = 1
    title.Text = "WARNING: RUSH INCOMING! HIDE NOW!"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 19
    title.Parent = frame
    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, 0, 0.45, 0)
    sub.Position = UDim2.new(0, 0, 0.55, 0)
    sub.BackgroundTransparency = 1
    sub.Text = string.format("Approaching fast! Remaining: %.1fs", warnTime or 4.5)
    sub.TextColor3 = Color3.fromRGB(255, 220, 200)
    sub.Font = Enum.Font.GothamMedium
    sub.TextSize = 14
    sub.Parent = frame
    sg.Parent = CoreGui
    Hub.RushBanner = sg
    local sound = Instance.new("Sound")
    sound.SoundId = "rbxassetid://9069609200"
    sound.Volume = 1.0
    sound.Parent = Camera
    sound:Play()
    sound.Ended:Connect(function() sound:Destroy() end)
    if Config.Survival.AutoHideOnRush then
        task.spawn(function()
            local spots = CollectionService:GetTagged("HidingSpot")
            local myChar = LocalPlayer.Character
            local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
            if root and #spots > 0 then
                local bestSpot, bestDist = nil, math.huge
                for _, s in ipairs(spots) do
                    local dist = (s:GetPivot().Position - root.Position).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        bestSpot = s
                    end
                end
                if bestSpot then
                    root.CFrame = bestSpot:GetPivot() * CFrame.new(0, 1, 0)
                    task.wait(0.1)
                    for _, p in ipairs(bestSpot:GetDescendants()) do
                        if p:IsA("ProximityPrompt") then
                            fireproximityprompt(p, 0)
                            break
                        end
                    end
                end
            end
        end)
    end
    task.spawn(function()
        local t0 = os.clock()
        local dur = warnTime or 4.5
        while os.clock() - t0 < dur and Hub.RushBanner == sg do
            local rem = math.max(0, dur - (os.clock() - t0))
            sub.Text = string.format("Approaching fast! Remaining: %.1fs", rem)
            frame.BackgroundColor3 = (math.floor((os.clock() - t0) * 5) % 2 == 0) and Color3.fromRGB(180, 20, 30) or Color3.fromRGB(60, 10, 15)
            task.wait(0.1)
        end
        if Hub.RushBanner == sg then
            sg:Destroy()
            Hub.RushBanner = nil
        end
    end)
end

if Remotes and Remotes:FindFirstChild("MonsterEvent") then
    table.insert(Hub.Connections, Remotes.MonsterEvent.OnClientEvent:Connect(function(event, data)
        if event == "RushWarn" or event == "Rush" then
            local dur = (data and typeof(data) == "table" and data.warn) or 4.5
            showRushWarning(dur)
        end
    end))
end

local function freezePioneerStatues()
    if not Config.Survival.PioneerFreeze or not Remotes or not Remotes:FindFirstChild("Sight") then return end
    local watchables = CollectionService:GetTagged("Watchable")
    if #watchables == 0 then return end
    local payload = {}
    for _, statue in ipairs(watchables) do
        local monsterId = statue:GetAttribute("MonsterId")
        if monsterId then
            payload[monsterId] = true
        end
    end
    if next(payload) ~= nil then
        Remotes.Sight:FireServer(payload)
    end
end

if Remotes and Remotes:FindFirstChild("Minigame") then
    table.insert(Hub.Connections, Remotes.Minigame.OnClientEvent:Connect(function(action, id, gameType, opts)
        if action == "Start" and Config.Survival.AutoSolveMinigames then
            task.delay(0.2, function()
                Remotes.Minigame:FireServer("Done", id)
            end)
        end
    end))
end

local function processPromptsAndItems()
    local myChar = LocalPlayer.Character
    local root = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local myPos = root and root.Position
    if Config.Survival.InstantPrompts then
        for _, p in ipairs(workspace:GetDescendants()) do
            if p:IsA("ProximityPrompt") then
                p.HoldDuration = 0
                if p.MaxActivationDistance < 22 then
                    p.MaxActivationDistance = 22
                end
            end
        end
    end
    if Config.Survival.AutoGrabItems and myPos then
        local run = workspace:FindFirstChild("Run")
        local container = run or workspace
        for _, obj in ipairs(container:GetDescendants()) do
            if obj:IsA("Model") and (obj.Name:sub(1, 7) == "Pickup_" or obj:GetAttribute("Item")) then
                local pivot = obj:GetPivot().Position
                if (pivot - myPos).Magnitude <= 16 then
                    for _, p in ipairs(obj:GetDescendants()) do
                        if p:IsA("ProximityPrompt") then
                            fireproximityprompt(p, 0)
                            break
                        end
                    end
                end
            end
        end
    end
end

local function processMovement()
    if not MovementController then return end
    if Config.Movement.InfiniteStamina then
        MovementController.adrenaline = true
        MovementController.stamina = MovementController.maxStamina and MovementController.maxStamina() or 100
        MovementController.exhausted = false
        MovementController.noSprint = false
    else
        MovementController.adrenaline = false
    end
    MovementController.speedMul = Config.Movement.SpeedMultiplier
    if Config.Movement.AntiStun then
        MovementController.stunUntil = 0
        MovementController.locked = false
    end
    if Config.Movement.DoorNoclip then
        for _, door in ipairs(CollectionService:GetTagged("Door")) do
            local leaf = door:FindFirstChild("Leaf")
            if leaf then
                for _, part in ipairs(leaf:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end
    end
end

table.insert(Hub.Connections, RunService.Stepped:Connect(function()
    if Config.Movement.Noclip then
        local char = LocalPlayer.Character
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    p.CanCollide = false
                end
            end
        end
    end
end))

table.insert(Hub.Connections, RunService.Heartbeat:Connect(function()
    processMovement()
    freezePioneerStatues()
end))

local lastPromptScan = 0
table.insert(Hub.Connections, RunService.RenderStepped:Connect(function()
    updateESP()
    if os.clock() - lastPromptScan > 0.25 then
        lastPromptScan = os.clock()
        processPromptsAndItems()
    end
end))

local function buildUI()
    local window = LiquidGlass.new({
        Title = "KHRUSHCHYOVKA",
        Subtitle = "Survival & Automation - v1.0",
        Keybind = Enum.KeyCode.RightShift,
        Size = UDim2.fromOffset(720, 490),
    })
    Hub.Window = window
    Hub.UI = window.ScreenGui
    window:OnUnload(function()
        if Hub.Window == window then Hub.Window = nil end
        Hub:Unload()
    end)

    local tabs = {
        Visuals = window:CreateTab("Visuals & ESP", "eye"),
        Movement = window:CreateTab("Movement", "move"),
        Survival = window:CreateTab("Survival", "shield"),
    }
    tabs.Visuals:AddSection("Monsters & Map ESP")
    tabs.Visuals:AddToggle("Monster & Statue ESP", Config.Visuals.MonsterESP, function(v) Config.Visuals.MonsterESP = v end, "Visuals.MonsterESP", { Description = "Highlights active Walkers, Janitor, Neighbor, and Pioneer." })
    tabs.Visuals:AddToggle("Items & Keys ESP", Config.Visuals.ItemESP, function(v) Config.Visuals.ItemESP = v end, "Visuals.ItemESP", { Description = "Highlights all keys, tools, batteries, and collectibles." })
    tabs.Visuals:AddToggle("Doors ESP", Config.Visuals.DoorESP, function(v) Config.Visuals.DoorESP = v end, "Visuals.DoorESP", { Description = "Shows all room doors, door numbers, and locked states." })
    tabs.Visuals:AddToggle("Loot Containers ESP", Config.Visuals.LootESP, function(v) Config.Visuals.LootESP = v end, "Visuals.LootESP", { Description = "Highlights drawers, cabinets, mailboxes, and safes." })
    tabs.Visuals:AddToggle("Hiding Spots ESP", Config.Visuals.HidingESP, function(v) Config.Visuals.HidingESP = v end, "Visuals.HidingESP", { Description = "Highlights wardrobes, under-beds, and tables." })
    tabs.Visuals:AddSection("Lighting")
    tabs.Visuals:AddToggle("Fullbright & Clear Fog", Config.Visuals.Fullbright, function(v) Config.Visuals.Fullbright = v applyFullbright(v) end, "Visuals.Fullbright", { Description = "Crystal clear illumination in the dark Soviet apartments." })

    tabs.Movement:AddSection("Stamina & Speed")
    tabs.Movement:AddToggle("Infinite Stamina", Config.Movement.InfiniteStamina, function(v) Config.Movement.InfiniteStamina = v end, "Movement.InfiniteStamina", { Description = "Adrenaline lock bypasses stamina drain completely." })
    tabs.Movement:AddSlider("Sprint Speed Multiplier", 1.0, 3.0, Config.Movement.SpeedMultiplier, function(v) Config.Movement.SpeedMultiplier = v end, "Movement.SpeedMultiplier", { Step = 0.1, Suffix = "x" })
    tabs.Movement:AddSection("Collision & Debuffs")
    tabs.Movement:AddToggle("Door Noclip", Config.Movement.DoorNoclip, function(v) Config.Movement.DoorNoclip = v end, "Movement.DoorNoclip", { Description = "Walk through all closed and locked doors naturally." })
    tabs.Movement:AddToggle("Player Noclip", Config.Movement.Noclip, function(v) Config.Movement.Noclip = v end, "Movement.Noclip", { Description = "Pass through any wall, obstacle, or barricade." })
    tabs.Movement:AddToggle("Anti-Stun / Anti-Lock", Config.Movement.AntiStun, function(v) Config.Movement.AntiStun = v end, "Movement.AntiStun", { Description = "Prevents movement locks, stuns, and slow debuffs." })

    tabs.Survival:AddSection("Rush & Pioneer")
    tabs.Survival:AddToggle("Rush Warning & Siren", Config.Survival.RushWarning, function(v) Config.Survival.RushWarning = v end, "Survival.RushWarning", { Description = "On-screen alert banner with timer whenever Rush triggers." })
    tabs.Survival:AddToggle("Pioneer Auto-Freeze", Config.Survival.PioneerFreeze, function(v) Config.Survival.PioneerFreeze = v end, "Survival.PioneerFreeze", { Description = "Spoofs sight rays so the Pioneer statue NEVER moves." })
    tabs.Survival:AddToggle("Auto-Hide on Rush", Config.Survival.AutoHideOnRush, function(v) Config.Survival.AutoHideOnRush = v end, "Survival.AutoHideOnRush", { Description = "Automatically enters nearest wardrobe when Rush is near." })
    tabs.Survival:AddSection("Interaction & Items")
    tabs.Survival:AddToggle("Instant Proximity Prompts", Config.Survival.InstantPrompts, function(v) Config.Survival.InstantPrompts = v end, "Survival.InstantPrompts", { Description = "Removes hold time on all doors, items, and drawers." })
    tabs.Survival:AddToggle("Auto-Grab Nearby Items", Config.Survival.AutoGrabItems, function(v) Config.Survival.AutoGrabItems = v end, "Survival.AutoGrabItems", { Description = "Automatically grabs nearby keys and supplies." })
    tabs.Survival:AddToggle("Auto-Solve Minigames", Config.Survival.AutoSolveMinigames, function(v) Config.Survival.AutoSolveMinigames = v end, "Survival.AutoSolveMinigames", { Description = "Instantly completes keypads, lockpicks, and fuse boxes." })
    tabs.Survival:AddSection("Interface")
    tabs.Survival:AddLabel("Menu: [RightShift] or [Insert]")
    tabs.Survival:AddButton("Unload Suite", function() Hub:Unload() end)

    for name, tab in pairs(tabs) do
        table.insert(Hub.Connections, tab.Page:GetPropertyChangedSignal("Visible"):Connect(function()
            if tab.Page.Visible then Hub.ActiveTab = name end
        end))
    end
    local function updateVisibility()
        Hub.Visible = window.Main.Visible
        Hub.IsMinimized = window.MiniPill.Visible
    end
    table.insert(Hub.Connections, window.Main:GetPropertyChangedSignal("Visible"):Connect(updateVisibility))
    table.insert(Hub.Connections, window.MiniPill:GetPropertyChangedSignal("Visible"):Connect(updateVisibility))
    tabs.Visuals:Select()
    applyFullbright(Config.Visuals.Fullbright)
    table.insert(Hub.Connections, UserInputService.InputBegan:Connect(function(input, gpe)
        if not gpe and not UserInputService:GetFocusedTextBox() and input.KeyCode == Enum.KeyCode.Insert then
            window:Toggle()
        end
    end))
end

function Hub:Unload()
    if Hub._Unloaded then return end
    Hub._Unloaded = true
    for _, conn in ipairs(Hub.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    Hub.Connections = {}
    for id, _ in pairs(Hub.ESPObjects) do
        cleanESP(id)
    end
    Hub.ESPObjects = {}
    applyFullbright(false)
    if MovementController then
        pcall(function()
            MovementController.speedMul = 1.0
            MovementController.adrenaline = false
        end)
    end
    if Hub.RushBanner then
        pcall(function() Hub.RushBanner:Destroy() end)
    end
    if Hub.Window then
        local window = Hub.Window
        Hub.Window = nil
        pcall(function() window:Unload() end)
    end
    Hub.UI = nil
    _G.KhrushchyovkaHub = nil
    print("[+] Khrushchyovka Hub completely unloaded.")
end

buildUI()
print("[+] Khrushchyovka [Horror] Suite initialized! Press RightShift or Insert to toggle GUI.")
