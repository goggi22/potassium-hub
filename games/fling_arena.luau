--[[
    ═══════════════════════════════════════════════════════════════════════════════
    FLING ARENA 💥 — ULTIMATE UTILITY & COMBAT SUITE
    ═══════════════════════════════════════════════════════════════════════════════
    Game        : Fling Arena 💥 (Place ID: 117273975798730 / Universe: 10772462583)
    Platform    : Potassium Executor / RPC Suite
    Design      : Potassium shared floating interface
    
    Features:
      • Combat: Fling Aura / Yeet Aura ([V]), Auto-Aim Silent Throw ([T]), Auto Grab Nearest Prop ([G]), Physics Touch Shockwave
      • Defense: QTE God / 100% Auto Break-Free, Anti-Ragdoll Fast Recovery
      • Movement: 3D Flight ([F]), Noclip ([N]), WalkSpeed & Jump Boost, Anti-Void Fall Saver
      • Visuals: Player ESP, Bot ESP, Grabbable High-Damage Props ESP, Visual Neon Aura Ring, Snaplines
      • Rewards: 1-Click Redeem All Codes (+13,000 Coins), Auto Claim Daily & Group Rewards
      • Hub Bridge: Native :Mount(tab) method + Topmost ScreenGui (renders above Escape menu)
    ═══════════════════════════════════════════════════════════════════════════════
]]

-- ─────────────────────────────────────────────────────────────────────────────
-- CLEANUP EXISTING INSTANCE
-- ─────────────────────────────────────────────────────────────────────────────
if getgenv and getgenv()._FlingArenaInstance then
    pcall(function()
        getgenv()._FlingArenaInstance:Unload()
    end)
    getgenv()._FlingArenaInstance = nil
end

local LiquidGlass = getgenv and getgenv().PotassiumUI
if not LiquidGlass then
    local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"
    url = url .. "?t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
    LiquidGlass = loadstring(game:HttpGet(url))()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ─────────────────────────────────────────────────────────────────────────────
-- CAPABILITY-SAFE TWEEN & TOPMOST GUI PARENTING
-- ─────────────────────────────────────────────────────────────────────────────
local function safeTween(instance, tweenInfo, goals)
    if not instance then return nil end
    local success, tween = pcall(function()
        return TweenService:Create(instance, tweenInfo, goals)
    end)
    if success and tween then
        pcall(function() tween:Play() end)
        return tween
    end
    return nil
end

local function SafeParent(gui, preferTopmost)
    local target
    if preferTopmost then
        if typeof(gethui) == "function" then
            pcall(function() target = gethui() end)
        end
        if not target then
            pcall(function() target = game:GetService("CoreGui") end)
        end
    end
    if not target then
        target = LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
    end
    if target then
        gui.Parent = target
    else
        pcall(function() gui.Parent = game:GetService("CoreGui") end)
    end
end

local function GetCharacterRoot(char)
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char.PrimaryPart
end

-- ─────────────────────────────────────────────────────────────────────────────
-- OVERLAY & WORLD VISUAL COLORS
-- ─────────────────────────────────────────────────────────────────────────────
local Theme = {
    Surface = Color3.fromRGB(36, 25, 31),
    SurfaceTrans = 0.02,
    SurfaceContainer = Color3.fromRGB(54, 38, 46),
    SurfaceContainerTrans = 0.02,
    SurfaceHigh = Color3.fromRGB(66, 47, 57),
    SurfaceHighTrans = 0.04,
    
    Primary = Color3.fromRGB(244, 167, 196),
    PrimaryContainer = Color3.fromRGB(108, 49, 76),
    OnPrimary = Color3.fromRGB(64, 24, 42),
    
    Accent = Color3.fromRGB(244, 167, 196),
    AccentContainer = Color3.fromRGB(88, 52, 69),
    
    RimLight = Color3.fromRGB(244, 167, 196),
    RimLightTrans = 0.55,
    BorderSubtle = Color3.fromRGB(132, 98, 113),
    BorderSubtleTrans = 0.55,
    
    OnSurface = Color3.fromRGB(246, 232, 238),
    OnSurfaceVariant = Color3.fromRGB(205, 174, 187),
    Outline = Color3.fromRGB(132, 98, 113),
    
    Player = Color3.fromRGB(255, 80, 90),
    Bot = Color3.fromRGB(80, 220, 255),
    Prop = Color3.fromRGB(255, 215, 60),
    Safe = Color3.fromRGB(80, 245, 140)
}

local FlingArena = {
    Version = "1.0.0",
    Active = true,
    Connections = {},
    ESPObjects = {},
    
    Config = {
        Fly = false,
        FlySpeed = 55,
        Noclip = false,
        SpeedBoost = false,
        WalkSpeed = 28,
        JumpPowerBoost = false,
        JumpPower = 70,
        AntiVoid = true,
        AntiVoidHeight = 110,
        
        AutoAimThrow = true,
        AutoQTE = true,
        FastRecovery = true,
        ThrowMultiplier = 1.0,
        
        FlingAura = false,
        FlingAuraRadius = 35,
        FlingAuraMode = "Scatter",
        FlingAuraPlayers = true,
        FlingAuraBots = true,
        FlingAuraProps = true,
        FlingAuraDelay = 0.08,
        FlingAuraVisual = true,
        PhysicsShockwave = false,
        
        PlayerESP = true,
        BotESP = true,
        PropESP = true,
        
        AutoRespawn = true,
    },
    
    LastSafePosition = Vector3.new(0, 220, 250)
}

local FlingRemotes = ReplicatedStorage:WaitForChild("Fling"):WaitForChild("Remotes")
local Remotes = {
    Grab = FlingRemotes:WaitForChild("Grab"),
    Release = FlingRemotes:WaitForChild("Release"),
    Throw = FlingRemotes:WaitForChild("Throw"),
    GrabState = FlingRemotes:WaitForChild("GrabState"),
    QTE = FlingRemotes:WaitForChild("QTE"),
    QTEResult = FlingRemotes:WaitForChild("QTEResult"),
    UseAbility = FlingRemotes:WaitForChild("UseAbility"),
    Redeem = FlingRemotes:WaitForChild("Redeem"),
    ClaimDaily = FlingRemotes:WaitForChild("ClaimDaily"),
    ClaimGroupReward = FlingRemotes:WaitForChild("ClaimGroupReward"),
    ClaimPass = FlingRemotes:WaitForChild("ClaimPass"),
    ClaimQuest = FlingRemotes:WaitForChild("ClaimQuest"),
    Respawn = FlingRemotes:WaitForChild("Respawn")
}

function FlingArena:GetClosestEnemy()
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    if not myRoot then return nil, 9999 end
    local closest, minDistance = nil, 9999
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local pRoot = GetCharacterRoot(player.Character)
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if pRoot and hum and hum.Health > 0 then
                local dist = (pRoot.Position - myRoot.Position).Magnitude
                if dist < minDistance then
                    minDistance = dist
                    closest = pRoot
                end
            end
        end
    end
    for _, bot in ipairs(CollectionService:GetTagged("Bot")) do
        if bot:IsDescendantOf(workspace) and bot:GetAttribute("BotAlive") == true then
            local bRoot = GetCharacterRoot(bot)
            if bRoot then
                local dist = (bRoot.Position - myRoot.Position).Magnitude
                if dist < minDistance then
                    minDistance = dist
                    closest = bRoot
                end
            end
        end
    end
    return closest, minDistance
end

function FlingArena:AutoThrow()
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    if not myRoot then return end
    local target, dist = self:GetClosestEnemy()
    local dir
    if target then
        dir = (target.Position + Vector3.new(0, 1.8, 0) - myRoot.Position).Unit
    else
        dir = Camera.CFrame.LookVector
    end
    Remotes.Throw:FireServer(dir)
end

function FlingArena:GrabClosestProp()
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    if not myRoot then return end
    local closestProp, minDistance = nil, 65
    for _, g in ipairs(CollectionService:GetTagged("Grabbable")) do
        if g:IsDescendantOf(workspace) and g.PrimaryPart then
            local dist = (g.PrimaryPart.Position - myRoot.Position).Magnitude
            if dist < minDistance then
                minDistance = dist
                closestProp = g.PrimaryPart
            end
        end
    end
    if closestProp then
        Remotes.Grab:FireServer(closestProp, closestProp.Position)
    end
end

function FlingArena:SetFlingAura(enabled)
    self.Config.FlingAura = enabled
    if self.FlingAuraToggleRef and self.FlingAuraToggleRef.Get() ~= enabled then
        self.FlingAuraToggleRef.Set(enabled)
    end
    self:UpdateAuraVisual()
end

function FlingArena:UpdateAuraVisual()
    local char = LocalPlayer.Character
    local root = GetCharacterRoot(char)
    if not root then return end
    local ring = root:FindFirstChild("FA_AuraRing")
    if not (self.Active and self.Config.FlingAura and self.Config.FlingAuraVisual) then
        if ring then ring.Visible = false end
        return
    end
    if not ring then
        ring = Instance.new("CylinderHandleAdornment")
        ring.Name = "FA_AuraRing"
        ring.Adornee = root
        ring.AlwaysOnTop = false
        ring.Color3 = Theme.Accent
        ring.Transparency = 0.65
        ring.Height = 0.08
        ring.Radius = self.Config.FlingAuraRadius or 35
        ring.CFrame = CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, 0, -2.7)
        ring.Parent = root
    else
        ring.Radius = self.Config.FlingAuraRadius or 35
        ring.Visible = true
    end
end

function FlingArena:CreateZapBeam(fromPos, toPos)
    if not self.Config.FlingAuraVisual then return end
    task.spawn(function()
        local part = Instance.new("Part")
        part.Name = "FA_ZapLine"
        part.Anchored = true
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
        part.Material = Enum.Material.Neon
        part.Color = Theme.Accent
        part.Transparency = 0.2
        part.CastShadow = false
        local dist = (toPos - fromPos).Magnitude
        part.Size = Vector3.new(0.25, 0.25, dist)
        part.CFrame = CFrame.lookAt((fromPos + toPos) / 2, toPos)
        part.Parent = workspace.Terrain
        local tween = safeTween(part, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Transparency = 1,
            Size = Vector3.new(0.02, 0.02, dist)
        })
        if tween then
            tween.Completed:Wait()
        else
            task.wait(0.18)
        end
        pcall(function() part:Destroy() end)
    end)
end

function FlingArena:GetAuraTargets()
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    if not myRoot then return {} end
    local targets = {}
    local radius = self.Config.FlingAuraRadius or 35
    local myPos = myRoot.Position
    if self.Config.FlingAuraPlayers then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local pRoot = GetCharacterRoot(player.Character)
                local hum = player.Character:FindFirstChildOfClass("Humanoid")
                if pRoot and hum and hum.Health > 0 then
                    local dist = (pRoot.Position - myPos).Magnitude
                    if dist <= radius then
                        table.insert(targets, { Part = pRoot, Dist = dist, Type = "Player", Model = player.Character })
                    end
                end
            end
        end
    end
    if self.Config.FlingAuraBots then
        for _, bot in ipairs(CollectionService:GetTagged("Bot")) do
            if bot:IsDescendantOf(workspace) and bot:GetAttribute("BotAlive") ~= false then
                local bRoot = GetCharacterRoot(bot)
                if bRoot then
                    local dist = (bRoot.Position - myPos).Magnitude
                    if dist <= radius then
                        table.insert(targets, { Part = bRoot, Dist = dist, Type = "Bot", Model = bot })
                    end
                end
            end
        end
        for _, dummy in ipairs(CollectionService:GetTagged("TestDummy")) do
            if dummy:IsDescendantOf(workspace) and not dummy:GetAttribute("NoGrab") then
                local dRoot = GetCharacterRoot(dummy)
                if dRoot then
                    local dist = (dRoot.Position - myPos).Magnitude
                    if dist <= radius then
                        table.insert(targets, { Part = dRoot, Dist = dist, Type = "Dummy", Model = dummy })
                    end
                end
            end
        end
    end
    if self.Config.FlingAuraProps then
        for _, prop in ipairs(CollectionService:GetTagged("Grabbable")) do
            if prop:IsDescendantOf(workspace) and prop.PrimaryPart then
                local dist = (prop.PrimaryPart.Position - myPos).Magnitude
                if dist <= radius then
                    table.insert(targets, { Part = prop.PrimaryPart, Dist = dist, Type = "Prop", Model = prop })
                end
            end
        end
    end
    table.sort(targets, function(a, b) return a.Dist < b.Dist end)
    return targets
end

function FlingArena:FlingTarget(target)
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    if not myRoot or not target or not target.Part then return end
    local targetPos = target.Part.Position
    local myPos = myRoot.Position
    local dir
    if self.Config.FlingAuraMode == "Sky" then
        dir = Vector3.new(0, 1, 0)
    elseif self.Config.FlingAuraMode == "Void" then
        local horiz = (targetPos - Vector3.new(0, targetPos.Y, 250))
        if horiz.Magnitude < 0.2 then
            dir = Vector3.new(0, -1, 0)
        else
            dir = (horiz.Unit + Vector3.new(0, 0.4, 0)).Unit
        end
    else
        local horiz = (targetPos - myPos) * Vector3.new(1, 0, 1)
        if horiz.Magnitude < 0.2 then
            dir = Vector3.new(0, 1, 0)
        else
            dir = (horiz.Unit + Vector3.new(0, 1.35, 0)).Unit
        end
    end
    if LocalPlayer:GetAttribute("FlingHolding") == true then
        Remotes.Throw:FireServer(dir)
        task.wait(0.02)
    end
    Remotes.Grab:FireServer(target.Part, targetPos)
    task.wait(0.04)
    Remotes.Throw:FireServer(dir)
    self:CreateZapBeam(myPos, targetPos)
end

function FlingArena:ProcessFlingAura()
    if not self.Config.FlingAura then return end
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    if not myRoot then return end
    local targets = self:GetAuraTargets()
    if #targets > 0 then
        local count = math.min(#targets, 2)
        for i = 1, count do
            self:FlingTarget(targets[i])
            if i < count then
                task.wait(0.03)
            end
        end
    end
end

function FlingArena:PulseShockwaveOnce()
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    if not myRoot then return end
    local targets = self:GetAuraTargets()
    for _, t in ipairs(targets) do
        self:FlingTarget(t)
        task.wait(0.025)
    end
end

function FlingArena:UpdatePhysicsShockwave()
    if not self.Config.PhysicsShockwave then return end
    local char = LocalPlayer.Character
    local root = GetCharacterRoot(char)
    if root then
        root.AssemblyAngularVelocity = Vector3.new(0, 350000, 0)
    end
end

function FlingArena:SetFly(enabled)
    if self.Config.Fly == enabled then return end
    self.Config.Fly = enabled
    if self.FlyToggleRef and self.FlyToggleRef.Get() ~= enabled then
        self.FlyToggleRef.Set(enabled)
    end
    local char = LocalPlayer.Character
    local root = GetCharacterRoot(char)
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not enabled and root then
        root.AssemblyLinearVelocity = Vector3.zero
    end
    if hum then
        hum.PlatformStand = false
    end
end

function FlingArena:UpdateFlight()
    if not self.Config.Fly then return end
    local char = LocalPlayer.Character
    local root = GetCharacterRoot(char)
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    hum.PlatformStand = true
    local moveDir = Vector3.zero
    local camCF = Camera.CFrame
    if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + camCF.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - camCF.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - camCF.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + camCF.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir = moveDir + Vector3.yAxis end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
        moveDir = moveDir - Vector3.yAxis
    end
    if moveDir.Magnitude > 0 then
        root.AssemblyLinearVelocity = moveDir.Unit * self.Config.FlySpeed
    else
        root.AssemblyLinearVelocity = Vector3.zero
    end
end

function FlingArena:UpdateNoclip()
    if not self.Config.Noclip then return end
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.CanCollide = false
        end
    end
end

function FlingArena:UpdateCharacter()
    local char = LocalPlayer.Character
    if not char then return end
    local root = GetCharacterRoot(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    if root.Position.Y > 180 and (not hum.FloorMaterial or hum.FloorMaterial ~= Enum.Material.Air) then
        self.LastSafePosition = root.Position + Vector3.new(0, 3, 0)
    end
    if self.Config.AntiVoid and root.Position.Y < self.Config.AntiVoidHeight then
        root.AssemblyLinearVelocity = Vector3.new(0, 80, 0)
        root.CFrame = CFrame.new(self.LastSafePosition)
    end
    if self.Config.SpeedBoost then
        hum.WalkSpeed = self.Config.WalkSpeed
    end
    if self.Config.JumpPowerBoost then
        hum.UseJumpPower = true
        hum.JumpPower = self.Config.JumpPower
    end
    if self.Config.FastRecovery then
        if char:GetAttribute("Ragdolled") or char:GetAttribute("KnockedOut") then
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
    end
end

function FlingArena:ClearESP(category)
    if category then
        if self.ESPObjects[category] then
            for inst, tag in pairs(self.ESPObjects[category]) do
                pcall(function() tag:Destroy() end)
            end
            self.ESPObjects[category] = {}
        end
    else
        for cat, list in pairs(self.ESPObjects) do
            for inst, tag in pairs(list) do
                pcall(function() tag:Destroy() end)
            end
        end
        self.ESPObjects = {}
    end
end

function FlingArena:CreateESPBillboard(targetPart, text, color, offset)
    local bb = Instance.new("BillboardGui")
    bb.Name = "FA_ESP_" .. math.random(1000, 9999)
    bb.Adornee = targetPart
    bb.Size = UDim2.new(0, 150, 0, 30)
    bb.StudsOffset = offset or Vector3.new(0, 2.4, 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = 600
    bb.ResetOnSpawn = false
    local container = Instance.new("Frame")
    container.Size = UDim2.fromScale(1, 1)
    container.BackgroundColor3 = Color3.fromRGB(15, 12, 22)
    container.BackgroundTransparency = 0.35
    container.BorderSizePixel = 0
    container.Parent = bb
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = container
    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Transparency = 0.35
    stroke.Thickness = 1.2
    stroke.Parent = container
    local label = Instance.new("TextLabel")
    label.Name = "Text"
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.TextSize = 11
    label.TextColor3 = color
    label.Text = text
    label.Parent = container
    SafeParent(bb, true)
    return bb
end

function FlingArena:CreateHighlight(targetModel, outlineColor, fillColor)
    local hl = Instance.new("Highlight")
    hl.Name = "FA_HL_" .. math.random(1000, 9999)
    hl.Adornee = targetModel
    hl.OutlineColor = outlineColor or Theme.Primary
    hl.FillColor = fillColor or outlineColor or Theme.Primary
    hl.OutlineTransparency = 0.1
    hl.FillTransparency = 0.75
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    SafeParent(hl, true)
    return hl
end

function FlingArena:UpdateESP()
    local myChar = LocalPlayer.Character
    local myRoot = GetCharacterRoot(myChar)
    local myPos = myRoot and myRoot.Position or (Camera and Camera.CFrame.Position) or Vector3.zero
    if not self.ESPObjects.Players then self.ESPObjects.Players = {} end
    local activePlayers = {}
    if self.Config.PlayerESP then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local char = player.Character
                local pRoot = GetCharacterRoot(char)
                if pRoot then
                    activePlayers[char] = true
                    local dist = math.floor((pRoot.Position - myPos).Magnitude)
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    local hp = hum and math.floor(hum.Health) or 100
                    local tag = self.ESPObjects.Players[char]
                    if not tag or not tag.Billboard or not tag.Billboard.Parent then
                        local bb = self:CreateESPBillboard(pRoot, "", Theme.Player, Vector3.new(0, 2.6, 0))
                        local hl = self:CreateHighlight(char, Theme.Player, Theme.Player)
                        tag = { Billboard = bb, Highlight = hl }
                        self.ESPObjects.Players[char] = tag
                    end
                    local label = tag.Billboard:FindFirstChild("Frame") and tag.Billboard.Frame:FindFirstChild("Text")
                    if label then
                        label.Text = string.format("👤 %s\n%dm • %d HP", player.DisplayName, dist, hp)
                    end
                end
            end
        end
    end
    for char, tag in pairs(self.ESPObjects.Players) do
        if not activePlayers[char] or not self.Config.PlayerESP then
            pcall(function() tag.Billboard:Destroy() end)
            pcall(function() tag.Highlight:Destroy() end)
            self.ESPObjects.Players[char] = nil
        end
    end
    if not self.ESPObjects.Bots then self.ESPObjects.Bots = {} end
    local activeBots = {}
    if self.Config.BotESP then
        for _, bot in ipairs(CollectionService:GetTagged("Bot")) do
            if bot:IsDescendantOf(workspace) and bot:GetAttribute("BotAlive") == true then
                local bRoot = GetCharacterRoot(bot)
                if bRoot then
                    activeBots[bot] = true
                    local dist = math.floor((bRoot.Position - myPos).Magnitude)
                    local tag = self.ESPObjects.Bots[bot]
                    if not tag or not tag.Billboard or not tag.Billboard.Parent then
                        local bb = self:CreateESPBillboard(bRoot, "", Theme.Bot, Vector3.new(0, 2.6, 0))
                        local hl = self:CreateHighlight(bot, Theme.Bot, Theme.Bot)
                        tag = { Billboard = bb, Highlight = hl }
                        self.ESPObjects.Bots[bot] = tag
                    end
                    local label = tag.Billboard:FindFirstChild("Frame") and tag.Billboard.Frame:FindFirstChild("Text")
                    if label then
                        label.Text = string.format("🤖 [BOT] %s\n%dm", bot.Name, dist)
                    end
                end
            end
        end
    end
    for bot, tag in pairs(self.ESPObjects.Bots) do
        if not activeBots[bot] or not self.Config.BotESP then
            pcall(function() tag.Billboard:Destroy() end)
            pcall(function() tag.Highlight:Destroy() end)
            self.ESPObjects.Bots[bot] = nil
        end
    end
    if not self.ESPObjects.Props then self.ESPObjects.Props = {} end
    local activeProps = {}
    if self.Config.PropESP then
        for _, prop in ipairs(CollectionService:GetTagged("Grabbable")) do
            if prop:IsDescendantOf(workspace) and prop.PrimaryPart then
                local pPart = prop.PrimaryPart
                local dist = math.floor((pPart.Position - myPos).Magnitude)
                if dist <= 180 then
                    activeProps[prop] = true
                    local tag = self.ESPObjects.Props[prop]
                    if not tag or not tag.Billboard or not tag.Billboard.Parent then
                        local bb = self:CreateESPBillboard(pPart, "", Theme.Prop, Vector3.new(0, 1.2, 0))
                        tag = { Billboard = bb }
                        self.ESPObjects.Props[prop] = tag
                    end
                    local label = tag.Billboard:FindFirstChild("Frame") and tag.Billboard.Frame:FindFirstChild("Text")
                    if label then
                        label.Text = string.format("📦 %s\n%dm", prop.Name, dist)
                    end
                end
            end
        end
    end
    for prop, tag in pairs(self.ESPObjects.Props) do
        if not activeProps[prop] or not self.Config.PropESP then
            pcall(function() tag.Billboard:Destroy() end)
            self.ESPObjects.Props[prop] = nil
        end
    end
end

function FlingArena:RedeemAllCodes()
    local codes = { "HAPPY", "RELEASE", "SCHOOL", "SPEEDRUN" }
    for _, code in ipairs(codes) do
        pcall(function() Remotes.Redeem:FireServer(code) end)
        task.wait(0.1)
    end
end

function FlingArena:ClaimAllRewards()
    pcall(function() Remotes.ClaimDaily:FireServer() end)
    pcall(function() Remotes.ClaimGroupReward:InvokeServer() end)
    pcall(function() Remotes.ClaimForever:FireServer() end)
end

function FlingArena:SetMenuVisible(visible)
    if not self.UI then return end
    self.UI:SetVisible(visible)
    if visible then
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        UserInputService.MouseIconEnabled = true
    end
end

function FlingArena:PopulateMovementTab(tab)
    tab:AddSection("Movement & Flight")
    self.FlyToggleRef = tab:AddToggle("3D Camera Flight ([F])", self.Config.Fly, function(v) self:SetFly(v) end, "Fly")
    tab:AddSlider("Flight Speed", 15, 160, self.Config.FlySpeed, function(v) self.Config.FlySpeed = v end, "FlySpeed", { Step = 1 })
    self.NoclipToggleRef = tab:AddToggle("Noclip (Phase Walls) [N]", self.Config.Noclip, function(v) self.Config.Noclip = v end, "Noclip")
    tab:AddToggle("Anti-Void Fall Saver", self.Config.AntiVoid, function(v) self.Config.AntiVoid = v end, "AntiVoid")

    tab:AddSection("Speed & Jump")
    tab:AddToggle("Speed Multiplier Boost", self.Config.SpeedBoost, function(v) self.Config.SpeedBoost = v end, "SpeedBoost")
    tab:AddSlider("WalkSpeed Override", 16, 65, self.Config.WalkSpeed, function(v) self.Config.WalkSpeed = v end, "WalkSpeed", { Step = 1 })
    tab:AddToggle("High Jump Boost", self.Config.JumpPowerBoost, function(v) self.Config.JumpPowerBoost = v end, "JumpPowerBoost")
    tab:AddSlider("JumpPower Override", 50, 140, self.Config.JumpPower, function(v) self.Config.JumpPower = v end, "JumpPower", { Step = 1 })
end

function FlingArena:PopulateCombatTab(tab)
    tab:AddSection("Fling Aura")
    self.FlingAuraToggleRef = tab:AddToggle("Fling Aura / Yeet Aura ([V])", self.Config.FlingAura, function(v) self:SetFlingAura(v) end, "FlingAura")
    tab:AddSlider("Aura Radius (Studs)", 15, 70, self.Config.FlingAuraRadius, function(v) self.Config.FlingAuraRadius = v self:UpdateAuraVisual() end, "FlingAuraRadius", { Step = 1 })
    local trajectory = self.Config.FlingAuraMode == "Sky" and "Sky Orbit" or (self.Config.FlingAuraMode == "Void" and "Void Pit" or "Scatter 360")
    tab:AddDropdown("Aura Trajectory", { "Scatter 360", "Sky Orbit", "Void Pit" }, trajectory, function(opt)
        if opt:find("Sky") then self.Config.FlingAuraMode = "Sky"
        elseif opt:find("Void") then self.Config.FlingAuraMode = "Void"
        else self.Config.FlingAuraMode = "Scatter" end
    end, "FlingAuraMode")
    tab:AddToggle("Target Enemy Players", self.Config.FlingAuraPlayers, function(v) self.Config.FlingAuraPlayers = v end, "FlingAuraPlayers")
    tab:AddToggle("Target Arena Bots", self.Config.FlingAuraBots, function(v) self.Config.FlingAuraBots = v end, "FlingAuraBots")
    tab:AddToggle("Target Heavy Props", self.Config.FlingAuraProps, function(v) self.Config.FlingAuraProps = v end, "FlingAuraProps")
    tab:AddToggle("Visual Aura Circle (Neon Ring)", self.Config.FlingAuraVisual, function(v) self.Config.FlingAuraVisual = v self:UpdateAuraVisual() end, "FlingAuraVisual")

    tab:AddSection("Shockwave & Defense")
    tab:AddToggle("Physics Touch Shockwave", self.Config.PhysicsShockwave, function(v)
        self.Config.PhysicsShockwave = v
        if not v then
            local char = LocalPlayer.Character
            local root = GetCharacterRoot(char)
            if root then root.AssemblyAngularVelocity = Vector3.zero end
        end
    end, "PhysicsShockwave")
    tab:AddButton("Instant 360 Shockwave Pulse", function() self:PulseShockwaveOnce() end)
    tab:AddToggle("Auto-Aim Silent Throw ([T])", self.Config.AutoAimThrow, function(v) self.Config.AutoAimThrow = v end, "AutoAimThrow")
    tab:AddToggle("QTE God / 100% Break-Free", self.Config.AutoQTE, function(v) self.Config.AutoQTE = v end, "AutoQTE")
    tab:AddToggle("Fast Recovery (Anti-Ragdoll)", self.Config.FastRecovery, function(v) self.Config.FastRecovery = v end, "FastRecovery")

    tab:AddSection("Quick Actions")
    tab:AddButton("Aim & Fling at Nearest Target ([T])", function() self:AutoThrow() end)
    tab:AddButton("Quick-Grab Nearest Prop ([G])", function() self:GrabClosestProp() end)
    tab:AddButton("Trigger Equipped Ability", function() Remotes.UseAbility:FireServer() end)
end

function FlingArena:PopulateVisualsTab(tab)
    tab:AddSection("Arena ESP")
    tab:AddToggle("Player ESP (Health & Box)", self.Config.PlayerESP, function(v) self.Config.PlayerESP = v if not v then self:ClearESP("Players") end end, "PlayerESP")
    tab:AddToggle("Bot ESP (Cyan Highlights)", self.Config.BotESP, function(v) self.Config.BotESP = v if not v then self:ClearESP("Bots") end end, "BotESP")
    tab:AddToggle("Grabbable Props ESP", self.Config.PropESP, function(v) self.Config.PropESP = v if not v then self:ClearESP("Props") end end, "PropESP")
end

function FlingArena:PopulateRewardsTab(tab)
    tab:AddSection("Codes & Rewards")
    tab:AddButton("Redeem All Codes (+13,000 Coins)", function() self:RedeemAllCodes() end)
    tab:AddButton("Claim Daily & Group Rewards", function() self:ClaimAllRewards() end)
    tab:AddToggle("Instant Auto-Respawn", self.Config.AutoRespawn, function(v) self.Config.AutoRespawn = v end, "AutoRespawn")
end

function FlingArena:PopulateBridgeTab(tab)
    tab:AddSection("Hub Integration")
    tab:AddParagraph("Fling Arena Hub Bridge", "Mount this suite with getgenv().FlingArena:Mount(tab).\nControls: [RightControl] menu, [F] Flight, [N] Noclip, [V] Fling Aura, [T] Aim-Throw, [G] Grab Prop.")
    tab:AddButton("Unload & Clean All Modules", function() self:Unload() end)
end

function FlingArena:BuildStandaloneUI()
    local ui = LiquidGlass.new({
        Title = "FLING ARENA",
        Subtitle = "Combat & Utility - v" .. self.Version,
        Keybind = Enum.KeyCode.RightControl,
        Size = UDim2.fromOffset(720, 490),
    })
    self.UI = ui
    self.StandaloneScreenGui = ui.ScreenGui
    self.StandaloneScreenGui.DisplayOrder = 2147483647
    self.MainFrame = ui.Main
    ui:OnUnload(function()
        if self.UI == ui then self.UI = nil end
        self:Unload()
    end)

    local movement = ui:CreateTab("Movement", "move")
    self:PopulateMovementTab(movement)
    self:PopulateCombatTab(ui:CreateTab("Combat", "swords"))
    self:PopulateVisualsTab(ui:CreateTab("Visuals", "eye"))
    self:PopulateRewardsTab(ui:CreateTab("Rewards", "gift"))
    self:PopulateBridgeTab(ui:CreateTab("Bridge", "settings"))
    movement:Select()
end

function FlingArena:Mount(tab)
    if not tab then return end
    self:PopulateMovementTab(tab)
    self:PopulateCombatTab(tab)
    self:PopulateVisualsTab(tab)
    self:PopulateRewardsTab(tab)
    self:PopulateBridgeTab(tab)
end

function FlingArena:Init()
    self:BuildStandaloneUI()
    local heartbeatConn = RunService.Heartbeat:Connect(function()
        if not self.Active then return end
        self:UpdateFlight()
        self:UpdateCharacter()
        self:UpdatePhysicsShockwave()
    end)
    table.insert(self.Connections, heartbeatConn)
    local steppedConn = RunService.Stepped:Connect(function()
        if not self.Active then return end
        self:UpdateNoclip()
    end)
    table.insert(self.Connections, steppedConn)
    task.spawn(function()
        while self.Active do
            if self.Config.FlingAura then
                pcall(function() self:ProcessFlingAura() end)
            end
            task.wait(self.Config.FlingAuraDelay or 0.08)
        end
    end)
    local charAddedConn = LocalPlayer.CharacterAdded:Connect(function()
        task.wait(0.5)
        self:UpdateAuraVisual()
    end)
    table.insert(self.Connections, charAddedConn)
    local qteConn = Remotes.QTE.OnClientEvent:Connect(function(action, token)
        if not self.Active or not self.Config.AutoQTE then return end
        if action == "Start" then
            task.wait(0.12)
            Remotes.QTEResult:FireServer(token, true)
        end
    end)
    table.insert(self.Connections, qteConn)
    local charDiedConn = LocalPlayer.CharacterAdded:Connect(function(char)
        if not self.Active or not self.Config.AutoRespawn then return end
        local hum = char:WaitForChild("Humanoid", 5)
        if hum then
            hum.Died:Connect(function()
                task.wait(0.5)
                Remotes.Respawn:FireServer()
            end)
        end
    end)
    table.insert(self.Connections, charDiedConn)
    local renderConn = RunService.RenderStepped:Connect(function()
        if not self.Active then return end
        if self.MainFrame and self.MainFrame.Visible then
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled = true
        end
    end)
    table.insert(self.Connections, renderConn)
    local menuOpenConn = GuiService.MenuOpened:Connect(function()
        if not self.Active then return end
        if self.MainFrame and self.MainFrame.Visible then
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled = true
        end
    end)
    table.insert(self.Connections, menuOpenConn)
    task.spawn(function()
        while self.Active do
            pcall(function() self:UpdateESP() end)
            task.wait(0.25)
        end
    end)
    local inputConn = UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.KeyCode == Enum.KeyCode.F then
            self:SetFly(not self.Config.Fly)
        elseif input.KeyCode == Enum.KeyCode.N then
            self.Config.Noclip = not self.Config.Noclip
            if self.NoclipToggleRef then
                self.NoclipToggleRef.Set(self.Config.Noclip)
            end
        elseif input.KeyCode == Enum.KeyCode.V then
            self:SetFlingAura(not self.Config.FlingAura)
        elseif input.KeyCode == Enum.KeyCode.T then
            self:AutoThrow()
        elseif input.KeyCode == Enum.KeyCode.G then
            self:GrabClosestProp()
        end
    end)
    table.insert(self.Connections, inputConn)
    print("[FlingArena] Suite initialized successfully.")
end

function FlingArena:Unload()
    if self._Unloaded then return end
    self._Unloaded = true
    self.Active = false
    self.Config.Fly = false
    self.Config.FlingAura = false
    self.Config.PhysicsShockwave = false
    self:UpdateAuraVisual()
    for _, conn in ipairs(self.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    self.Connections = {}
    self:ClearESP()
    local char = LocalPlayer.Character
    local root = GetCharacterRoot(char)
    if root then
        local ring = root:FindFirstChild("FA_AuraRing")
        if ring then pcall(function() ring:Destroy() end) end
        pcall(function() root.AssemblyAngularVelocity = Vector3.zero end)
    end
    if self.UI then
        local ui = self.UI
        self.UI = nil
        pcall(function() ui:Unload() end)
    end
    self.StandaloneScreenGui = nil
    self.MainFrame = nil
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.PlatformStand = false end
    print("[FlingArena] Unloaded successfully.")
end

getgenv()._FlingArenaInstance = FlingArena
getgenv().FlingArena = FlingArena
FlingArena:Init()
return FlingArena
