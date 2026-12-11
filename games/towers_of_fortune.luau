--[[
    ══════════════════════════════════════════════════════════════════════
    [🍀] TOWERS OF FORTUNE - FORTUNE HUB v2.8 (STREAMLINED EDITION)
    ══════════════════════════════════════════════════════════════════════
    Streamlined & Pure Architecture:
      • 100% Anti-Knockback: Weapons, Crits, Wind Charges, Explosions
      • InstaBreak: Instant block & lucky block destruction (0.02s)
      • Drop Vacuum / Auto-Loot: Sweeps nearby dropped items
      • Smart Dynamic Anti-Void: Safe recovery at Y < 45 (Lava Y = 4.3)
      • Engine 3D Flight: Developer Flying attribute bypass
      • Server Packet Kill Aura: Direct server attacks with crits
      • SafeWalk (EdgeGuard)
      • Player ESP & Chams: Health, distance, wallhack
      • Cmdr Developer Console: [F2]
      • Clean Unload System
    Toggle Menu: [RightShift] | Cmdr Console: [F2]
    ══════════════════════════════════════════════════════════════════════
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- Global Unload Handler
if getgenv().FortuneUnload then
    pcall(getgenv().FortuneUnload)
end
if Workspace.CurrentCamera:FindFirstChild("FortuneTracers") then
    pcall(function() Workspace.CurrentCamera.FortuneTracers:Destroy() end)
end

local PotassiumUI = getgenv().PotassiumUI
if not PotassiumUI then
    local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"
    local cacheBust = "?t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
    PotassiumUI = loadstring(game:HttpGet(url .. cacheBust))()
end

-- ──────────────────────────────────────────────────────────────────────
-- ENGINE RESOLUTION
-- ──────────────────────────────────────────────────────────────────────
local MCRemotes = ReplicatedStorage:WaitForChild("MCRemotes", 5)
local ActionRemote = MCRemotes and MCRemotes:FindFirstChild("Action")
local MotionRemote = MCRemotes and MCRemotes:FindFirstChild("Motion")
local CmdrClientMod = ReplicatedStorage:FindFirstChild("CmdrClient")
local CmdrClient = CmdrClientMod and require(CmdrClientMod)

local PoFClient = LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PoFClient", 5)
local MovementMod = PoFClient and PoFClient:FindFirstChild("Movement") and require(PoFClient.Movement)
local SettingsMod = PoFClient and PoFClient:FindFirstChild("Settings") and require(PoFClient.Settings)

local MCFolder = ReplicatedStorage:FindFirstChild("MC")
local ConfigMod = MCFolder and MCFolder:FindFirstChild("Config") and require(MCFolder.Config)
local PhysicsMod = MCFolder and MCFolder:FindFirstChild("Physics") and require(MCFolder.Physics)

local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local PlayerPhysicsMod = SharedFolder and SharedFolder:FindFirstChild("Physics") and SharedFolder.Physics:FindFirstChild("PlayerPhysics") and require(SharedFolder.Physics.PlayerPhysics)

local BlocksMod = PoFClient and PoFClient:FindFirstChild("Blocks") and require(PoFClient.Blocks)
local HudMod = PoFClient and PoFClient:FindFirstChild("Hud") and require(PoFClient.Hud)
local TouchMod = PoFClient and PoFClient:FindFirstChild("Touch") and require(PoFClient.Touch)
local CollisionMod = MCFolder and MCFolder:FindFirstChild("Collision") and require(MCFolder.Collision)

local BLOCK = 3 -- 3 studs per Minecraft block

-- ──────────────────────────────────────────────────────────────────────
-- HUB CONFIGURATION
-- ──────────────────────────────────────────────────────────────────────
getgenv().FortuneConfig = getgenv().FortuneConfig or {
    AntiKnockback = true,
    PacketKillAura = false,
    BowAimbot = false,
    AuraRange = 20,
    AuraDelay = 0.15,

    AntiVoid = true,
    Fly = false,
    FlySpeed = 55,
    EdgeGuard = true,
    Scaffold = false,

    InstaBreak = true,
    ProjectileTracer = true,
    AutoLoot = false,
    LootRange = 25,
    PlayerESP = true,
}

local Config = getgenv().FortuneConfig
Config.AntiKnockback = (Config.AntiKnockback ~= false)
Config.AntiVoid = (Config.AntiVoid ~= false)
Config.InstaBreak = (Config.InstaBreak ~= false)
Config.EdgeGuard = (Config.EdgeGuard ~= false)
Config.ProjectileTracer = (Config.ProjectileTracer ~= false)
Config.AuraRange = Config.AuraRange or 20
Config.FlySpeed = Config.FlySpeed or 55
Config.LootRange = Config.LootRange or 25

local Connections = {}
local MotionQueueRef = nil
local EmergencyPlatform = nil
local LastSafeCFrame = nil
local LastAuraTick = 0
local LastLootTick = 0
local isVacuuming = false

local function trackConn(conn)
    table.insert(Connections, conn)
    return conn
end

-- ──────────────────────────────────────────────────────────────────────
-- 1. INSTABREAK (FAST MINING & PRE-DIG NUKER)
-- ──────────────────────────────────────────────────────────────────────
local LastHoveredCell = nil
local HoverStartTick = 0

local function setupInstaBreak()
    if ConfigMod and hookfunction then
        pcall(function()
            if ConfigMod.breakTime and not ConfigMod._FortuneBreakHooked then
                ConfigMod._FortuneBreakHooked = true
                local oldBreak
                oldBreak = hookfunction(ConfigMod.breakTime, function(blockId, tool)
                    if Config.InstaBreak then
                        local normalTime = oldBreak(blockId, tool)
                        -- The server rejects breaks under ~0.28-0.30s (server anti-cheat)
                        -- math.max(0.28, normalTime * 0.5) hits the maximum safe server speed limit
                        return math.max(0.28, normalTime * 0.5)
                    end
                    return oldBreak(blockId, tool)
                end)
            end
        end)
    end

    -- Pre-Dig / Hover Nuker:
    -- When crosshair points at a breakable block, send 'dig' immediately in background.
    -- Once hovered for >= 0.28s, clicking breaks it in exactly 1 frame!
    trackConn(RunService.Heartbeat:Connect(function()
        if not Config.InstaBreak then return end
        if not BlocksMod then return end
        local target = BlocksMod.target
        if target and target.cell and target.part and target.part:GetAttribute("Breakable") == true then
            local cell = target.cell
            if cell ~= LastHoveredCell then
                LastHoveredCell = cell
                HoverStartTick = os.clock()
                pcall(function()
                    if ActionRemote then
                        ActionRemote:FireServer("dig", cell)
                    end
                end)
            end
        else
            LastHoveredCell = nil
        end
    end))

    -- 1-Frame Click Break:
    trackConn(UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 and Config.InstaBreak and BlocksMod then
            local target = BlocksMod.target
            if target and target.cell and target.part and target.part:GetAttribute("Breakable") == true then
                local cell = target.cell
                if os.clock() - HoverStartTick >= 0.28 then
                    pcall(function()
                        if ActionRemote then
                            ActionRemote:FireServer("break", cell)
                        end
                        if BlocksMod.finishDig then
                            BlocksMod.finishDig(target.part, cell)
                        end
                    end)
                end
            end
        end
    end))
end

-- ──────────────────────────────────────────────────────────────────────
-- 2. DROP VACUUM / AUTO-LOOT
-- ──────────────────────────────────────────────────────────────────────
local function setupAutoLoot()
    trackConn(RunService.Heartbeat:Connect(function()
        if not Config.AutoLoot or isVacuuming then return end
        if os.clock() - LastLootTick < 0.35 then return end

        local char = LocalPlayer.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return end

        local dropsFolder = Workspace:FindFirstChild("Drops")
        if not dropsFolder or #dropsFolder:GetChildren() == 0 then return end

        local myPos = root.Position
        local targetDrop = nil
        local closestDist = Config.LootRange

        for _, drop in ipairs(dropsFolder:GetChildren()) do
            if drop:IsA("BasePart") then
                local dist = (drop.Position - myPos).Magnitude
                if dist <= closestDist then
                    closestDist = dist
                    targetDrop = drop
                end
            end
        end

        if targetDrop and targetDrop.Parent then
            isVacuuming = true
            LastLootTick = os.clock()

            local savedCF = root.CFrame
            local dropPos = targetDrop.Position + Vector3.new(0, 1.2, 0)

            root.CFrame = CFrame.new(dropPos)
            if MovementMod and MovementMod.teleportLocal then
                pcall(function()
                    MovementMod.teleportLocal(
                        math.floor(dropPos.X / BLOCK),
                        math.floor(dropPos.Y / BLOCK),
                        math.floor(dropPos.Z / BLOCK)
                    )
                end)
            end

            task.delay(0.12, function()
                if root and root.Parent then
                    root.CFrame = savedCF
                    if MovementMod and MovementMod.teleportLocal then
                        pcall(function()
                            MovementMod.teleportLocal(
                                math.floor(savedCF.Position.X / BLOCK),
                                math.floor(savedCF.Position.Y / BLOCK),
                                math.floor(savedCF.Position.Z / BLOCK)
                            )
                        end)
                    end
                end
                isVacuuming = false
            end)
        end
    end))
end

-- ──────────────────────────────────────────────────────────────────────
-- 3. COMPLETE ANTI-KNOCKBACK
-- ──────────────────────────────────────────────────────────────────────
local function setupAntiKnockback()
    if MotionRemote and getconnections then
        pcall(function()
            local conns = getconnections(MotionRemote.OnClientEvent)
            for _, c in ipairs(conns) do
                if c.Function then
                    local ups = getupvalues(c.Function)
                    for idx, val in pairs(ups) do
                        if type(val) == "table" and idx == 3 then
                            MotionQueueRef = val
                            break
                        end
                    end
                end
            end
        end)
    end

    if PlayerPhysicsMod and hookfunction then
        pcall(function()
            if PlayerPhysicsMod.addMotion and not PlayerPhysicsMod._FortuneAddHooked then
                PlayerPhysicsMod._FortuneAddHooked = true
                local oldAdd
                oldAdd = hookfunction(PlayerPhysicsMod.addMotion, function(state, motionVec)
                    if Config.AntiKnockback then return end
                    return oldAdd(state, motionVec)
                end)
            end
        end)
    end

    if PhysicsMod and hookfunction then
        pcall(function()
            if PhysicsMod.knockback and not PhysicsMod._FortuneKbHooked then
                PhysicsMod._FortuneKbHooked = true
                local oldKb
                oldKb = hookfunction(PhysicsMod.knockback, function(curMotion, onGround, p20, p21, p22, p23)
                    if Config.AntiKnockback then return curMotion end
                    return oldKb(curMotion, onGround, p20, p21, p22, p23)
                end)
            end

            if PhysicsMod.explosionPush and not PhysicsMod._FortuneExpHooked then
                PhysicsMod._FortuneExpHooked = true
                local oldPush
                oldPush = hookfunction(PhysicsMod.explosionPush, function(pos, entPos, mot, ...)
                    if Config.AntiKnockback then return mot end
                    return oldPush(pos, entPos, mot, ...)
                end)
            end

            if PhysicsMod.smashKnockback and not PhysicsMod._FortuneSmashHooked then
                PhysicsMod._FortuneSmashHooked = true
                local oldSmash
                oldSmash = hookfunction(PhysicsMod.smashKnockback, function(mot, ...)
                    if Config.AntiKnockback then return mot end
                    return oldSmash(mot, ...)
                end)
            end
        end)
    end

    trackConn(RunService.Heartbeat:Connect(function()
        if not Config.AntiKnockback then return end

        if MotionQueueRef and type(MotionQueueRef) == "table" and #MotionQueueRef > 0 then
            table.clear(MotionQueueRef)
        end

        if not Config.Fly and LocalPlayer.Character then
            local root = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if root then
                local vel = root.AssemblyLinearVelocity
                if math.abs(vel.X) > 35 or math.abs(vel.Z) > 35 or vel.Y > 40 then
                    root.AssemblyLinearVelocity = Vector3.new(
                        math.clamp(vel.X, -22, 22),
                        math.clamp(vel.Y, -25, 12),
                        math.clamp(vel.Z, -22, 22)
                    )
                end
            end
        end
    end))
end

-- ──────────────────────────────────────────────────────────────────────
-- 4. SMART DYNAMIC ANTI-VOID
-- ──────────────────────────────────────────────────────────────────────
local function recoverPlayer()
    local char = LocalPlayer.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local targetCF = LastSafeCFrame or CFrame.new(0, 95, 0)

    if not EmergencyPlatform or not EmergencyPlatform.Parent then
        EmergencyPlatform = Instance.new("Part")
        EmergencyPlatform.Name = "FortuneAntiVoidPad"
        EmergencyPlatform.Size = Vector3.new(12, 1, 12)
        EmergencyPlatform.Transparency = 1
        EmergencyPlatform.Anchored = true
        EmergencyPlatform.CanCollide = true
        EmergencyPlatform.Parent = Workspace
    end
    EmergencyPlatform.CFrame = targetCF * CFrame.new(0, -2.5, 0)

    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    root.CFrame = targetCF * CFrame.new(0, 3, 0)

    if MovementMod and MovementMod.teleportLocal then
        pcall(function()
            local bx = math.floor(targetCF.Position.X / BLOCK)
            local by = math.floor((targetCF.Position.Y + 3) / BLOCK)
            local bz = math.floor(targetCF.Position.Z / BLOCK)
            MovementMod.teleportLocal(bx, by, bz)
        end)
    end

    task.delay(1.5, function()
        if EmergencyPlatform and EmergencyPlatform.Parent then
            EmergencyPlatform:Destroy()
            EmergencyPlatform = nil
        end
    end)
end

local function setupAntiVoid()
    trackConn(RunService.Heartbeat:Connect(function()
        if not Config.AntiVoid then return end
        local char = LocalPlayer.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then return end

        local curY = root.Position.Y

        if curY > 55 and hum.FloorMaterial ~= Enum.Material.Air then
            LastSafeCFrame = root.CFrame
        end

        -- Safe trigger height 45 (Lava begins at 4.3)
        if curY < 45 then
            recoverPlayer()
        end
    end))
end

-- ──────────────────────────────────────────────────────────────────────
-- 5. NATIVE 3D FLIGHT
-- ──────────────────────────────────────────────────────────────────────
local flyConn = nil
local function toggleFlight(enable)
    Config.Fly = enable
    LocalPlayer:SetAttribute("Flying", enable)

    if flyConn then
        flyConn:Disconnect()
        flyConn = nil
    end

    if enable then
        flyConn = RunService.RenderStepped:Connect(function(dt)
            if not Config.Fly then return end
            local char = LocalPlayer.Character
            if not char then return end
            local root = char:FindFirstChild("HumanoidRootPart")
            if not root then return end

            local moveDir = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + Camera.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - Camera.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - Camera.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + Camera.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir = moveDir + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir = moveDir - Vector3.new(0, 1, 0) end

            if moveDir.Magnitude > 0 then
                root.AssemblyLinearVelocity = moveDir.Unit * Config.FlySpeed
            else
                root.AssemblyLinearVelocity = Vector3.zero
            end
        end)
        trackConn(flyConn)
    else
        LocalPlayer:SetAttribute("Flying", false)
        local char = LocalPlayer.Character
        if char and char:FindFirstChild("HumanoidRootPart") then
            char.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
        end
    end
end

-- ──────────────────────────────────────────────────────────────────────
-- 6. SERVER PACKET KILL AURA (WITH AUTOMATIC CRITICALS)
-- ──────────────────────────────────────────────────────────────────────
local function setupPacketKillAura()
    trackConn(RunService.Heartbeat:Connect(function()
        if not Config.PacketKillAura or not ActionRemote then return end
        if os.clock() - LastAuraTick < Config.AuraDelay then return end

        local char = LocalPlayer.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return end

        local myPos = root.Position
        local targetChar = nil
        local closestDist = Config.AuraRange

        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local enemyRoot = player.Character:FindFirstChild("HumanoidRootPart")
                local enemyHum = player.Character:FindFirstChildOfClass("Humanoid")
                local eid = player.Character:GetAttribute("Eid")

                if enemyRoot and enemyHum and enemyHum.Health > 0 and eid then
                    local dist = (enemyRoot.Position - myPos).Magnitude
                    if dist <= closestDist then
                        closestDist = dist
                        targetChar = player.Character
                    end
                end
            end
        end

        if targetChar then
            local eid = targetChar:GetAttribute("Eid")
            local enemyRoot = targetChar:FindFirstChild("HumanoidRootPart")
            if eid and enemyRoot then
                local attackDir = (enemyRoot.Position - myPos).Unit
                ActionRemote:FireServer("attack", eid, attackDir, true)
                LastAuraTick = os.clock()
            end
        end
    end))
end

-- ──────────────────────────────────────────────────────────────────────
-- 7. AUTO-PARKOUR (DAILY LOBBY CLAIM)
-- ──────────────────────────────────────────────────────────────────────
local function runAutoParkour()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local origCF = root.CFrame
    local startPadPos = Vector3.new(-52.5, 89.5, 55.5)
    local finishPadPos = Vector3.new(55.5, 149.5, 49.5)

    root.CFrame = CFrame.new(startPadPos)
    if MovementMod and MovementMod.teleportLocal then
        pcall(function()
            MovementMod.teleportLocal(
                math.floor(startPadPos.X / BLOCK),
                math.floor(startPadPos.Y / BLOCK),
                math.floor(startPadPos.Z / BLOCK)
            )
        end)
    end

    task.wait(0.6)
    root.CFrame = CFrame.new(finishPadPos)
    if MovementMod and MovementMod.teleportLocal then
        pcall(function()
            MovementMod.teleportLocal(
                math.floor(finishPadPos.X / BLOCK),
                math.floor(finishPadPos.Y / BLOCK),
                math.floor(finishPadPos.Z / BLOCK)
            )
        end)
    end

    task.wait(0.6)
    root.CFrame = origCF
end

-- ──────────────────────────────────────────────────────────────────────
-- 8. CMDR DEVELOPER CONSOLE INTEGRATION
-- ──────────────────────────────────────────────────────────────────────
local function setupCmdrConsole()
    if CmdrClient then
        pcall(function()
            CmdrClient:SetEnabled(true)
            CmdrClient:SetActivationKeys({ Enum.KeyCode.F2 })
            CmdrClient:SetActivationUnlocksMouse(true)
        end)
    end
end

-- ──────────────────────────────────────────────────────────────────────
-- 9. EDGEGUARD (SAFEWALK)
-- ──────────────────────────────────────────────────────────────────────
local function syncSettingsHooks()
    if SettingsMod and SettingsMod.data then
        SettingsMod.data.edgeGuard = Config.EdgeGuard
    end
end

trackConn(RunService.Heartbeat:Connect(syncSettingsHooks))

-- ──────────────────────────────────────────────────────────────────────
-- 10. FULL PLAYER ESP & CHAMS
-- ──────────────────────────────────────────────────────────────────────
local function applyESP(player)
    if player == LocalPlayer then return end

    local function onChar(char)
        task.wait(0.2)
        if not char:IsDescendantOf(Workspace) then return end

        local hl = char:FindFirstChild("FortuneHighlight") or Instance.new("Highlight")
        hl.Name = "FortuneHighlight"
        hl.FillColor = Color3.fromRGB(240, 70, 70)
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.55
        hl.OutlineTransparency = 0.1
        hl.Enabled = Config.PlayerESP
        hl.Parent = char

        local head = char:WaitForChild("Head", 5)
        if head then
            local bb = head:FindFirstChild("FortuneBillboard") or Instance.new("BillboardGui")
            bb.Name = "FortuneBillboard"
            bb.Size = UDim2.new(0, 160, 0, 46)
            bb.StudsOffset = Vector3.new(0, 2.5, 0)
            bb.AlwaysOnTop = true
            bb.Enabled = Config.PlayerESP
            bb.Parent = head

            local nameLbl = bb:FindFirstChild("NameLbl") or Instance.new("TextLabel")
            nameLbl.Name = "NameLbl"
            nameLbl.Size = UDim2.new(1, 0, 0, 16)
            nameLbl.BackgroundTransparency = 1
            nameLbl.Font = Enum.Font.GothamBold
            nameLbl.TextSize = 12
            nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
            nameLbl.TextStrokeTransparency = 0.2
            nameLbl.Text = player.DisplayName
            nameLbl.Parent = bb

            local infoLbl = bb:FindFirstChild("InfoLbl") or Instance.new("TextLabel")
            infoLbl.Name = "InfoLbl"
            infoLbl.Size = UDim2.new(1, 0, 0, 14)
            infoLbl.Position = UDim2.new(0, 0, 0, 16)
            infoLbl.BackgroundTransparency = 1
            infoLbl.Font = Enum.Font.GothamMedium
            infoLbl.TextSize = 11
            infoLbl.TextColor3 = Color3.fromRGB(0, 230, 153)
            infoLbl.TextStrokeTransparency = 0.2
            infoLbl.Text = "HP: 100% | 0m"
            infoLbl.Parent = bb
        end
    end

    if player.Character then onChar(player.Character) end
    trackConn(player.CharacterAdded:Connect(onChar))
end

for _, p in ipairs(Players:GetPlayers()) do applyESP(p) end
trackConn(Players.PlayerAdded:Connect(applyESP))

trackConn(RunService.RenderStepped:Connect(function()
    if not Config.PlayerESP then return end
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local head = p.Character:FindFirstChild("Head")
            local hum = p.Character:FindFirstChildOfClass("Humanoid")
            local root = p.Character:FindFirstChild("HumanoidRootPart")

            if head then
                local bb = head:FindFirstChild("FortuneBillboard")
                if bb then
                    local infoLbl = bb:FindFirstChild("InfoLbl")
                    if infoLbl and myRoot and root and hum then
                        local dist = math.floor((root.Position - myRoot.Position).Magnitude)
                        local hp = math.floor(hum.Health)
                        infoLbl.Text = string.format("HP: %d | %dm", hp, dist)
                    end
                end
            end
        end
    end
end))

-- ──────────────────────────────────────────────────────────────────────
-- 11. CLEAN UNLOAD IMPLEMENTATION
-- ──────────────────────────────────────────────────────────────────────
local Hub = nil
local cleanedUp = false

local function cleanupSuite()
    if cleanedUp then return end
    cleanedUp = true
    for _, conn in ipairs(Connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Connections)

    Config.Fly = false
    Config.PacketKillAura = false
    Config.AntiKnockback = false
    Config.AutoLoot = false
    LocalPlayer:SetAttribute("Flying", false)

    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then
            local hl = p.Character:FindFirstChild("FortuneHighlight")
            if hl then hl:Destroy() end
            local head = p.Character:FindFirstChild("Head")
            if head then
                local bb = head:FindFirstChild("FortuneBillboard")
                if bb then bb:Destroy() end
            end
        end
    end

    if EmergencyPlatform and EmergencyPlatform.Parent then
        EmergencyPlatform:Destroy()
        EmergencyPlatform = nil
    end

    getgenv().FortuneUnload = nil
end

local function unloadHub()
    if Hub then
        Hub:Unload()
    else
        cleanupSuite()
    end
end

getgenv().FortuneUnload = unloadHub

-- ──────────────────────────────────────────────────────────────────────
-- ──────────────────────────────────────────────────────────────────────
-- 8. SCAFFOLD (TRUE AUTO-BRIDGE)
-- ──────────────────────────────────────────────────────────────────────
local LastScaffoldPlaceTick = 0

local function getPlaceableBlockSlot()
    local hudState = HudMod and HudMod.state
    if not hudState or not hudState.inv then return nil end
    for slot = 1, 9 do
        local item = hudState.inv[slot]
        if item and item.id then
            local def = ConfigMod and ConfigMod.Items and ConfigMod.Items[item.id]
            if def and def.kind == "block" and not def.passable and not def.web then
                return slot, item.id
            end
        end
    end
    return nil
end

local function setupScaffold()
    trackConn(RunService.Heartbeat:Connect(function()
        if not Config.Scaffold then return end
        local char = LocalPlayer.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return end

        if os.clock() - LastScaffoldPlaceTick < 0.04 then return end

        local vel = root.AssemblyLinearVelocity
        local flatVel = Vector3.new(vel.X, 0, vel.Z)
        local isMoving = (flatVel.Magnitude > 0.3)
        local moveDir = isMoving and flatVel.Unit or Vector3.new(0, 0, 0)

        local isSpaceDown = UserInputService:IsKeyDown(Enum.KeyCode.Space)
        local feetPos = root.Position - Vector3.new(0, 2.6, 0)
        
        -- Lead ahead in direction of movement
        local lead = isMoving and (moveDir * 1.5) or Vector3.new(0, 0, 0)
        local targetPos = feetPos + lead

        local cellX = math.floor(targetPos.X / BLOCK)
        local cellY = math.floor((feetPos.Y - 0.2) / BLOCK)
        local cellZ = math.floor(targetPos.Z / BLOCK)

        if isSpaceDown then
            -- Tower up mode
            cellY = math.floor((feetPos.Y + 0.5) / BLOCK) - 1
            root.AssemblyLinearVelocity = Vector3.new(vel.X, math.max(vel.Y, 28), vel.Z)
        end

        local targetCell = Vector3.new(cellX, cellY, cellZ)

        local isSolid = false
        if CollisionMod and CollisionMod.cellSolid then
            isSolid = CollisionMod.cellSolid(cellX, cellY, cellZ)
        end

        if not isSolid then
            local slot, blockId = getPlaceableBlockSlot()
            if slot or (BlocksMod and BlocksMod.placeCell) then
                LastScaffoldPlaceTick = os.clock()
                pcall(function()
                    local feet = MovementMod and MovementMod.feet and MovementMod.feet() or (root.Position / BLOCK)
                    if ActionRemote then
                        ActionRemote:FireServer("place", targetCell, feet)
                    end
                    if BlocksMod and BlocksMod.placeCell then
                        BlocksMod.placeCell(targetCell)
                    end
                end)
            end
        end
    end))
end

-- ──────────────────────────────────────────────────────────────────────
-- 9. BOW & PROJECTILE AIMBOT
-- ──────────────────────────────────────────────────────────────────────
local function getBestAimbotTarget(maxDist)
    maxDist = maxDist or 150
    local char = LocalPlayer.Character
    if not char then return nil end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local cam = Workspace.CurrentCamera
    local camPos = cam.CFrame.Position
    local camLook = cam.CFrame.LookVector

    local bestTarget = nil
    local bestScore = math.huge

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local tRoot = p.Character.HumanoidRootPart
            local hum = p.Character:FindFirstChildOfClass("Humanoid")
            if (not hum or hum.Health > 0) and p.Character:GetAttribute("Dead") ~= true then
                local delta = tRoot.Position - camPos
                local dist = delta.Magnitude
                if dist <= maxDist and dist > 2 then
                    local dir = delta.Unit
                    local dot = camLook:Dot(dir)
                    if dot > 0.15 then
                        local score = dist * (1.5 - dot)
                        if score < bestScore then
                            bestScore = score
                            bestTarget = p.Character
                        end
                    end
                end
            end
        end
    end
    return bestTarget
end

local function solveBallisticAim(targetChar, projKind)
    local cam = Workspace.CurrentCamera
    local eye = cam.CFrame.Position
    local tRoot = targetChar:FindFirstChild("HumanoidRootPart")
    if not tRoot then return nil end

    local targetPos = tRoot.Position + Vector3.new(0, 0.5, 0)
    local targetVel = tRoot.AssemblyLinearVelocity

    -- Physics properties for projectile
    local speed = 25 * BLOCK -- arrow default ~75 studs/s
    local g = 0.05 * BLOCK   -- 0.15 studs/tick^2
    if projKind == "wind_charge" then
        speed = 36 * BLOCK   -- ~108 studs/s
        g = 0
    elseif projKind == "ender_pearl" or projKind == "snowball" or projKind == "egg" then
        speed = 15 * BLOCK   -- ~45 studs/s
        g = 0.03 * BLOCK
    end

    local delta = targetPos - eye
    local dist = delta.Magnitude
    local timeOfFlight = dist / speed

    -- Predict target movement
    local predictedPos = targetPos + (Vector3.new(targetVel.X, 0, targetVel.Z) * timeOfFlight)

    -- Compensate for gravity drop
    local drop = 0.5 * g * (timeOfFlight * 20)^2 * 0.0025
    local aimTarget = predictedPos + Vector3.new(0, drop, 0)

    return (aimTarget - eye).Unit
end

local function setupProjectileAimbot()
    if ActionRemote and hookfunction then
        pcall(function()
            if not ActionRemote._FortuneAimHooked then
                ActionRemote._FortuneAimHooked = true
                local oldFireServer
                oldFireServer = hookfunction(ActionRemote.FireServer, function(self, action, arg1, arg2, arg3)
                    if Config.BowAimbot and self == ActionRemote then
                        if action == "useStop" and typeof(arg1) == "Vector3" then
                            -- Bow release
                            local target = getBestAimbotTarget(160)
                            if target then
                                local solvedDir = solveBallisticAim(target, "arrow")
                                if solvedDir then
                                    arg1 = solvedDir
                                end
                            end
                        elseif action == "use" and typeof(arg1) == "Vector3" then
                            -- Wind Charge, Pearl, Snowball
                            local hudState = HudMod and HudMod.state
                            local heldId = hudState and hudState.inv and hudState.selected and hudState.inv[hudState.selected] and hudState.inv[hudState.selected].id
                            if heldId == "wind_charge" or heldId == "ender_pearl" or heldId == "snowball" or heldId == "egg" then
                                local target = getBestAimbotTarget(130)
                                if target then
                                    local solvedDir = solveBallisticAim(target, heldId)
                                    if solvedDir then
                                        arg1 = solvedDir
                                    end
                                end
                            end
                        end
                    end
                    return oldFireServer(self, action, arg1, arg2, arg3)
                end)
            end
        end)
    end
end

-- ──────────────────────────────────────────────────────────────────────
-- 10. PROJECTILE TRAJECTORY TRACER (PEARL / CHARGE / BOW)
-- ──────────────────────────────────────────────────────────────────────
local TracerFolder = nil

local function getTracerFolder()
    if not TracerFolder or not TracerFolder.Parent then
        TracerFolder = Instance.new("Folder")
        TracerFolder.Name = "FortuneTracers"
        TracerFolder.Parent = Workspace.CurrentCamera
    end
    return TracerFolder
end

local function clearTracers()
    if TracerFolder and TracerFolder.Parent then
        TracerFolder:ClearAllChildren()
    end
end

local function drawTracerPath(points, hitPos, hitNormal, color)
    local folder = getTracerFolder()
    folder:ClearAllChildren()

    for i = 1, #points - 1 do
        local p1 = points[i]
        local p2 = points[i+1]
        local dist = (p2 - p1).Magnitude
        if dist > 0.05 then
            local seg = Instance.new("Part")
            seg.Name = "ArcSeg"
            seg.Anchored = true
            seg.CanCollide = false
            seg.CanQuery = false
            seg.CanTouch = false
            seg.Material = Enum.Material.Neon
            seg.Color = color
            seg.Size = Vector3.new(0.08, 0.08, dist)
            seg.CFrame = CFrame.lookAt(p1:Lerp(p2, 0.5), p2)
            seg.Parent = folder
        end
    end

    if hitPos then
        local marker = Instance.new("Part")
        marker.Name = "ImpactMarker"
        marker.Anchored = true
        marker.CanCollide = false
        marker.CanQuery = false
        marker.CanTouch = false
        marker.Shape = Enum.PartType.Cylinder
        marker.Material = Enum.Material.Neon
        marker.Color = color
        marker.Size = Vector3.new(0.08, 1.8, 1.8)
        local normal = hitNormal or Vector3.new(0, 1, 0)
        marker.CFrame = CFrame.lookAt(hitPos + normal * 0.05, hitPos + normal * 2) * CFrame.Angles(0, math.rad(90), 0)
        marker.Parent = folder
    end
end

local function setupProjectileTracer()
    trackConn(RunService.RenderStepped:Connect(function()
        if not Config.ProjectileTracer then
            clearTracers()
            return
        end

        local hudState = HudMod and HudMod.state
        if not hudState or not hudState.inv or not hudState.selected then
            clearTracers()
            return
        end

        local slotItem = hudState.inv[hudState.selected]
        if not slotItem or not slotItem.id then
            clearTracers()
            return
        end

        local id = slotItem.id
        local itemDef = ConfigMod and ConfigMod.Items and ConfigMod.Items[id]

        local isProjectile = false
        local projKind = nil
        local speed = 15 * BLOCK
        local g = 0.03 * BLOCK
        local drag = 0.99
        local color = Color3.fromRGB(180, 80, 255) -- Purple for Pearl

        if id == "ender_pearl" or id == "pearl" then
            isProjectile = true
            projKind = "pearl"
            speed = 15 * BLOCK
            g = 0.03 * BLOCK
            color = Color3.fromRGB(190, 80, 255)
        elseif id == "wind_charge" then
            isProjectile = true
            projKind = "wind_charge"
            speed = 36 * BLOCK
            g = 0
            drag = 1.0
            color = Color3.fromRGB(80, 220, 255)
        elseif itemDef and itemDef.kind == "bow" then
            isProjectile = true
            projKind = "bow"
            speed = 25 * BLOCK
            g = 0.05 * BLOCK
            color = Color3.fromRGB(255, 215, 0)
        elseif id == "snowball" or id == "egg" then
            isProjectile = true
            projKind = "snowball"
            speed = 15 * BLOCK
            g = 0.03 * BLOCK
            color = Color3.fromRGB(240, 240, 255)
        end

        if not isProjectile then
            clearTracers()
            return
        end

        local cam = Workspace.CurrentCamera
        local origin = cam.CFrame.Position
        local look = cam.CFrame.LookVector
        local vel = look * speed

        local points = { origin }
        local cur = origin
        local hitPos, hitNormal = nil, nil

        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        local exclude = { getTracerFolder() }
        if LocalPlayer.Character then table.insert(exclude, LocalPlayer.Character) end
        rayParams.FilterDescendantsInstances = exclude

        for step = 1, 35 do
            local t = step * 0.7
            local nextPos
            if drag >= 0.9999 then
                nextPos = origin + vel * (t * 0.05) - Vector3.new(0, g, 0) * ((t * (t - 1)) / 2 * 0.05)
            else
                local S = (1 - (drag ^ t)) / (1 - drag)
                nextPos = origin + vel * (S * 0.05) - Vector3.new(0, g, 0) * (((t - S) / (1 - drag)) * 0.05)
            end

            local ray = Workspace:Raycast(cur, nextPos - cur, rayParams)
            if ray then
                table.insert(points, ray.Position)
                hitPos = ray.Position
                hitNormal = ray.Normal
                break
            else
                table.insert(points, nextPos)
                cur = nextPos
            end
        end

        drawTracerPath(points, hitPos, hitNormal, color)
    end))
end

-- 12. SHARED POTASSIUM UI
-- ──────────────────────────────────────────────────────────────────────
Hub = PotassiumUI.new({
    Title = "FORTUNE HUB",
    Subtitle = "Towers of Fortune · v2.8",
    Keybind = Enum.KeyCode.RightShift,
    PanicKey = Enum.KeyCode.End,
    ConfigFolder = "TowersOfFortune",
})
Hub:OnUnload(cleanupSuite)
Hub:SetStatus("v2.8 · RightShift: menu · F2: Cmdr")

local CombatTab = Hub:CreateTab("Combat", "combat")
local MovementTab = Hub:CreateTab("Movement", "movement")
local WorldTab = Hub:CreateTab("World & Loot", "world")

local function createToggleCard(tab, title, description, defaultState, callback, flag, favorite)
    return tab:AddToggle(title, defaultState, callback, flag, {
        Description = description,
        Favorite = favorite == true,
    })
end

local function createSliderCard(tab, title, description, minVal, maxVal, defaultVal, suffix, callback, flag)
    return tab:AddSlider(title, minVal, maxVal, defaultVal, callback, flag, {
        Step = 1,
        Suffix = suffix,
        Description = description,
    })
end

-- ──────────────────────────────────────────────────────────────────────
-- POPULATE CLEAN TABS
-- ──────────────────────────────────────────────────────────────────────

-- 1. COMBAT
CombatTab:AddSection("Protection")
createToggleCard(CombatTab, "Anti-Knockback (No KB)", "Zero velocity on weapon attacks, crits & explosions", Config.AntiKnockback, function(v)
    Config.AntiKnockback = v
end, "AntiKnockback", true)

CombatTab:AddSection("Targeting")
createToggleCard(CombatTab, "Packet Kill Aura", "Direct server attack packets with guaranteed critical hits", Config.PacketKillAura, function(v)
    Config.PacketKillAura = v
end, "PacketKillAura")

createToggleCard(CombatTab, "Bow & Wind Charge Aimbot", "Ballistic predictive aim with gravity and velocity lead compensation", Config.BowAimbot, function(v)
    Config.BowAimbot = v
end, "BowAimbot")

createSliderCard(CombatTab, "Aura Range", "Maximum target radius in studs", 10, 30, Config.AuraRange, " studs", function(v)
    Config.AuraRange = v
end, "AuraRange")

-- 2. MOVEMENT
MovementTab:AddSection("Recovery")
createToggleCard(MovementTab, "Dynamic Anti-Void", "Safe tower recovery before touching lava", Config.AntiVoid, function(v)
    Config.AntiVoid = v
end, "AntiVoid", true)

MovementTab:AddSection("Flight")
createToggleCard(MovementTab, "Engine 3D Flight", "Developer Flying attribute bypass with WASD + Space/Shift", Config.Fly, function(v)
    toggleFlight(v)
end, "Fly")

createSliderCard(MovementTab, "Flight Speed", "Movement speed during 3D flight", 25, 120, Config.FlySpeed, " studs/s", function(v)
    Config.FlySpeed = v
end, "FlySpeed")

MovementTab:AddSection("SafeWalk & Building")
createToggleCard(MovementTab, "SafeWalk (EdgeGuard)", "Engine block-lock preventing falling off platform edges", Config.EdgeGuard, function(v)
    Config.EdgeGuard = v
    syncSettingsHooks()
end, "EdgeGuard")

createToggleCard(MovementTab, "Scaffold (Auto-Bridge)", "Automatically places blocks beneath feet while sprinting over air", Config.Scaffold, function(v)
    Config.Scaffold = v
end, "Scaffold")

-- 3. WORLD & LOOT
WorldTab:AddSection("Mining")
createToggleCard(WorldTab, "InstaBreak (Fast Mining)", "Pre-digs hovered blocks & breaks at server speed limit 0.28s without desync", Config.InstaBreak, function(v)
    Config.InstaBreak = v
end, "InstaBreak")

WorldTab:AddSection("Projectile Preview")
createToggleCard(WorldTab, "Projectile Trajectory Tracer", "3D predictive landing beam for Ender Pearls, Wind Charges & Bows", Config.ProjectileTracer, function(v)
    Config.ProjectileTracer = v
    if not v then clearTracers() end
end, "ProjectileTracer")

WorldTab:AddSection("Loot")
createToggleCard(WorldTab, "Drop Vacuum / Auto-Loot", "Sweeps nearby dropped items directly into inventory", Config.AutoLoot, function(v)
    Config.AutoLoot = v
end, "AutoLoot")

createSliderCard(WorldTab, "Loot Radius", "Maximum sweep radius for dropped items", 10, 60, Config.LootRange, " studs", function(v)
    Config.LootRange = v
end, "LootRange")

WorldTab:AddSection("Player Overlays")
createToggleCard(WorldTab, "Player ESP & Chams", "Wallhack highlight with player health and distance", Config.PlayerESP, function(v)
    Config.PlayerESP = v
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then
            local hl = p.Character:FindFirstChild("FortuneHighlight")
            if hl then hl.Enabled = v end
            local head = p.Character:FindFirstChild("Head")
            if head then
                local bb = head:FindFirstChild("FortuneBillboard")
                if bb then bb.Enabled = v end
            end
        end
    end
end, "PlayerESP")

WorldTab:AddSection("Lobby & Developer Console")
WorldTab:AddParagraph("Auto-Parkour", "Instantly teleports to Start and Finish to grab lobby prize")
WorldTab:AddButton("Auto-Parkour (Daily Claim)", function()
    task.spawn(runAutoParkour)
end)

WorldTab:AddParagraph("Cmdr Developer Console", "Opens/Closes the official Cmdr terminal (or press F2)")
WorldTab:AddButton("Toggle Cmdr Developer Console", function()
    if CmdrClient then
        CmdrClient:Toggle()
    end
end)

WorldTab:AddSection("Session")
WorldTab:AddLabel("RightShift: toggle menu · F2: Cmdr console · End: unload")
WorldTab:AddButton("Unload", unloadHub)

CombatTab:Select()

-- Initialize All Systems
setupAntiKnockback()
setupInstaBreak()
setupScaffold()
setupProjectileAimbot()
setupProjectileTracer()
setupAutoLoot()
setupAntiVoid()
setupPacketKillAura()
setupCmdrConsole()
syncSettingsHooks()

print("[Potassium] Fortune Engine Hub v2.8 loaded! Menu: [RightShift] | Cmdr: [F2]")
