--[[
    ══════════════════════════════════════════════════════════════════════════════════
    [⚔️] 1.8 KIT PVP (Place ID: 72393956865647) — ULTIMATE COMBAT & UTILITY SUITE
    ══════════════════════════════════════════════════════════════════════════════════
    Target Game : [⚔️] 1.8 KIT PVP (Roblox ID: 72393956865647)
    Platform    : Potassium Executor / Luau Environment
    Design      : Potassium shared floating interface
    Author      : PHANTOM END

    Reversed Engine Architecture:
      • Physics & Combat: Custom Minecraft 1.8 simulation engine in Luau
      • Networking: Custom packet protocol over ReplicatedStorage.Shared.Network
      • Entity System: ReplicatedStorage.Client.Controller_4.EntityRenderer
      • Combat Controller: ReplicatedStorage.Client.Controller_4.CombatController_4
      • Movement Controller: ReplicatedStorage.Client.Controller_4.MovementController_4
      • Camera System: ReplicatedStorage.Client.Controller_4.CameraController
    ══════════════════════════════════════════════════════════════════════════════════
]]

if getgenv and getgenv()._KitPvPInstance then
    pcall(function()
        getgenv()._KitPvPInstance:Unload()
    end)
    getgenv()._KitPvPInstance = nil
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
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local Config = require(ReplicatedStorage.Shared.Config)
local Network = require(ReplicatedStorage.Shared.Network)
local MovementPhysics = require(ReplicatedStorage.Shared.MovementPhysics)
local LookSweep = require(ReplicatedStorage.Shared.LookSweep)
local ItemLookup = require(ReplicatedStorage.Shared.ItemLookup)

local ControllerFolder = ReplicatedStorage.Client:WaitForChild("Controller_4")
local CombatController = require(ControllerFolder:WaitForChild("CombatController_4"))
local MovementController = require(ControllerFolder:WaitForChild("MovementController_4"))
local EntityRenderer = require(ControllerFolder:WaitForChild("EntityRenderer"))
local CameraController = require(ControllerFolder:WaitForChild("CameraController"))
local ViewmodelController = require(ControllerFolder:WaitForChild("ViewmodelController"))
local InventoryController = require(ControllerFolder:WaitForChild("InventoryController"))
local AimTargeting = require(ControllerFolder:WaitForChild("AimTargeting"))

local AttackFunction = nil
local HitEntityFunction = nil
pcall(function()
    local startUvs = getupvalues(CombatController.start)
    local updateLoop = startUvs[2]
    AttackFunction = getupvalues(updateLoop)[2]
    local attackUvs = getupvalues(AttackFunction)
    HitEntityFunction = attackUvs[9]
end)

local OriginalApplyAttackSlowdown = MovementController.applyAttackSlowdown
local OriginalReach = CombatController.getReach()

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
    RimLight = Color3.fromRGB(244, 167, 196),
    RimLightTrans = 0.55,
    BorderSubtle = Color3.fromRGB(132, 98, 113),
    BorderSubtleTrans = 0.55,
    OnSurface = Color3.fromRGB(246, 232, 238),
    OnSurfaceVariant = Color3.fromRGB(205, 174, 187),
    Outline = Color3.fromRGB(132, 98, 113),
    Gold = Color3.fromRGB(255, 215, 60),
    Diamond = Color3.fromRGB(70, 230, 240),
    Purple = Color3.fromRGB(200, 120, 255),
    Green = Color3.fromRGB(100, 240, 150),
    Common = Color3.fromRGB(180, 190, 210),
    Danger = Color3.fromRGB(255, 95, 105)
}

local KitPvP = {
    Version = "3.0.0",
    PlaceId = 72393956865647,
    Connections = {},
    Highlights = {},
    ESPObjects = {},
    LocalHealth = 20,
    LocalMaxHealth = 20,
    InPvPArea = false,
    LastAuraAttack = 0,
    LastAutoClick = 0,
    LastAutoEat = 0,
    Config = {
        KillAura = false,
        AuraRange = 4.5,
        AuraCPS = 12,
        AuraTargetMode = "Distance",
        SilentAim = true,
        SnapAim = false,
        Reach = true,
        CustomReach = 4.5,
        NoSlow = true,
        AutoClicker = false,
        AutoClickerCPS = 14,
        AntiKnockback = true,
        VelocityHorizontal = 0,
        VelocityVertical = 0,
        AutoSprint = true,
        Speed = false,
        SpeedMultiplier = 1.3,
        Fly = false,
        FlySpeed = 35,
        ESPBoxes = true,
        ESPHealth = true,
        ESPNames = true,
        ESPTracers = false,
        Chams = true,
        PvPAlert = true,
        AutoEat = false,
        EatThreshold = 10,
    }
}

function KitPvP:HookVelocitySignals()
    pcall(function()
        local getSignal = getupvalues(Network.Connect)[1]
        local signals = getupvalues(getSignal)[1]
        local velSig = signals["server_velocity_4"]
        if velSig and velSig.connections and #velSig.connections > 0 then
            self.OriginalVelCallback = velSig.connections[1]
            velSig.connections[1] = function(vec, ...)
                if KitPvP.Config.AntiKnockback and typeof(vec) == "Vector3" then
                    local h = KitPvP.Config.VelocityHorizontal / 100
                    local v = KitPvP.Config.VelocityVertical / 100
                    vec = Vector3.new(vec.X * h, vec.Y * v, vec.Z * h)
                end
                return KitPvP.OriginalVelCallback(vec, ...)
            end
        end
        local pushSig = signals["server_push"]
        if pushSig and pushSig.connections and #pushSig.connections > 0 then
            self.OriginalPushCallback = pushSig.connections[1]
            pushSig.connections[1] = function(vec, ...)
                if KitPvP.Config.AntiKnockback and typeof(vec) == "Vector3" then
                    local h = KitPvP.Config.VelocityHorizontal / 100
                    local v = KitPvP.Config.VelocityVertical / 100
                    vec = Vector3.new(vec.X * h, vec.Y * v, vec.Z * h)
                end
                return KitPvP.OriginalPushCallback(vec, ...)
            end
        end
    end)
end

function KitPvP:UnhookVelocitySignals()
    pcall(function()
        local getSignal = getupvalues(Network.Connect)[1]
        local signals = getupvalues(getSignal)[1]
        if signals["server_velocity_4"] and self.OriginalVelCallback then
            signals["server_velocity_4"].connections[1] = self.OriginalVelCallback
        end
        if signals["server_push"] and self.OriginalPushCallback then
            signals["server_push"].connections[1] = self.OriginalPushCallback
        end
    end)
end

function KitPvP:ApplyNoSlowHook()
    if self.Config.NoSlow then
        MovementController.applyAttackSlowdown = function() end
    else
        MovementController.applyAttackSlowdown = OriginalApplyAttackSlowdown
    end
end

function KitPvP:GetValidTargets()
    local myPos = MovementController.getPosition()
    if not myPos then return {} end
    local list = EntityRenderer.getEntityViewList_4()
    local targets = {}
    for _, ent in ipairs(list) do
        if ent.player and ent.player ~= LocalPlayer and ent.health and ent.health > 0 then
            if CombatController.canFight_4(ent) then
                local dist = (ent.position - myPos).Magnitude
                if dist <= self.Config.AuraRange then
                    table.insert(targets, { entity = ent, distance = dist, health = ent.health })
                end
            end
        end
    end
    if self.Config.AuraTargetMode == "LowestHP" then
        table.sort(targets, function(a, b) return a.health < b.health end)
    else
        table.sort(targets, function(a, b) return a.distance < b.distance end)
    end
    return targets
end

function KitPvP:FaceTarget(targetPos)
    local myEye = MovementController.getEyePosition_4()
    if not myEye then return end
    local dir = (targetPos - myEye).Unit
    local yaw = math.atan2(-dir.X, -dir.Z)
    local pitch = math.atan2(dir.Y, Vector3.new(dir.X, 0, dir.Z).Magnitude)
    CameraController.setLook(yaw, pitch)
end

function KitPvP:ExecuteAuraAttack(target)
    if not target or not target.id then return end
    pcall(function() ViewmodelController.swing_4() end)
    local myPos = MovementController.getPosition()
    local targetPos = target.position
    local hitPoint = targetPos + Vector3.new(0, 1.0, 0)
    local lookDir = (hitPoint - (MovementController.getEyePosition_4() or myPos)).Unit
    if self.Config.SnapAim then
        self:FaceTarget(hitPoint)
    end
    if HitEntityFunction then
        local lookOverride = self.Config.SilentAim and lookDir or nil
        pcall(function() HitEntityFunction(target, hitPoint, lookOverride) end)
    else
        pcall(function()
            local lastTick = EntityRenderer.getLastUpdateTick()
            local lookTurn = self.Config.SilentAim and LookSweep.ANY_TURN or CameraController.getLookTurn()
            Network.Fire("client_request_attack_4", target.id, Vector3.new(0, 1.0, 0), lastTick, targetPos, lookTurn, target.fromUpdateTick)
        end)
    end
end

function KitPvP:UpdateFlight()
    if not self.Config.Fly then return end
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
    local flyVel
    if moveDir.Magnitude > 0 then
        flyVel = moveDir.Unit * (self.Config.FlySpeed / 10)
    else
        flyVel = Vector3.zero
    end
    pcall(function() setupvalue(MovementController.getVelocity, 1, flyVel) end)
end

function KitPvP:UpdateMovementMods()
    if self.Config.AutoSprint then
        pcall(function() setupvalue(MovementController.applyAttackSlowdown, 1, true) end)
    end
    if self.Config.Speed and not self.Config.Fly then
        pcall(function()
            local currentVel = MovementController.getVelocity()
            if currentVel and (math.abs(currentVel.X) > 0.05 or math.abs(currentVel.Z) > 0.05) then
                local mult = self.Config.SpeedMultiplier
                local newVel = Vector3.new(currentVel.X * mult, currentVel.Y, currentVel.Z * mult)
                setupvalue(MovementController.getVelocity, 1, newVel)
            end
        end)
    end
end

function KitPvP:UpdateChams()
    local list = EntityRenderer.getEntityViewList_4()
    local activeIds = {}
    for _, ent in ipairs(list) do
        if ent.player and ent.player ~= LocalPlayer and ent.highlightAdornee then
            activeIds[ent.id] = true
            if self.Config.Chams then
                local hl = self.Highlights[ent.id]
                if not hl or hl.Parent ~= ent.highlightAdornee then
                    if hl then hl:Destroy() end
                    hl = Instance.new("Highlight")
                    hl.Name = "KitPvP_Chams"
                    hl.Adornee = ent.highlightAdornee
                    hl.FillTransparency = 0.45
                    hl.OutlineTransparency = 0.1
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.Parent = ent.highlightAdornee
                    self.Highlights[ent.id] = hl
                end
                local canFight = CombatController.canFight_4(ent)
                if canFight then
                    hl.FillColor = Theme.Danger
                    hl.OutlineColor = Theme.Gold
                else
                    hl.FillColor = Theme.Primary
                    hl.OutlineColor = Theme.Diamond
                end
            end
        end
    end
    for id, hl in pairs(self.Highlights) do
        if not activeIds[id] or not self.Config.Chams then
            pcall(function() hl:Destroy() end)
            self.Highlights[id] = nil
        end
    end
end

function KitPvP:UpdateESP()
    local list = EntityRenderer.getEntityViewList_4()
    local myPos = MovementController.getPosition()
    local activeIds = {}
    for _, ent in ipairs(list) do
        if ent.player and ent.player ~= LocalPlayer and ent.health and ent.health > 0 then
            local id = ent.id
            activeIds[id] = true
            local drawPos = EntityRenderer.getEntityDrawPosition(id)
            if not drawPos and ent.position then
                drawPos = ent.position * Config.studsPerBlock
            end
            if drawPos then
                local screenPos, onScreen = Camera:WorldToViewportPoint(drawPos)
                local headPos, headOnScreen = Camera:WorldToViewportPoint(drawPos + Vector3.new(0, 5.4, 0))
                local espObj = self.ESPObjects[id]
                if not espObj then
                    espObj = self:CreateESPDrawing()
                    self.ESPObjects[id] = espObj
                end
                if onScreen and headOnScreen then
                    local boxHeight = math.abs(headPos.Y - screenPos.Y)
                    local boxWidth = boxHeight * 0.55
                    local topLeft = Vector2.new(screenPos.X - boxWidth / 2, headPos.Y)
                    local dist = myPos and math.floor((ent.position - myPos).Magnitude) or 0
                    local hp = ent.health or 20
                    local hpPercent = math.clamp(hp / 20, 0, 1)
                    local hpColor = hp > 13 and Theme.Green or (hp > 6 and Theme.Gold or Theme.Danger)
                    if self.Config.ESPBoxes and espObj.Box then
                        espObj.Box.Position = UDim2.fromOffset(topLeft.X, topLeft.Y)
                        espObj.Box.Size = UDim2.fromOffset(boxWidth, boxHeight)
                        espObj.Box.Visible = true
                    elseif espObj.Box then espObj.Box.Visible = false end
                    if self.Config.ESPHealth and espObj.HpBarContainer then
                        espObj.HpBarContainer.Position = UDim2.fromOffset(topLeft.X - 5, topLeft.Y)
                        espObj.HpBarContainer.Size = UDim2.fromOffset(3, boxHeight)
                        espObj.HpBarFill.Size = UDim2.new(1, 0, hpPercent, 0)
                        espObj.HpBarFill.Position = UDim2.new(0, 0, 1 - hpPercent, 0)
                        espObj.HpBarFill.BackgroundColor3 = hpColor
                        espObj.HpBarContainer.Visible = true
                    elseif espObj.HpBarContainer then espObj.HpBarContainer.Visible = false end
                    if self.Config.ESPNames and espObj.NameTag then
                        espObj.NameTag.Position = UDim2.fromOffset(topLeft.X + boxWidth / 2, topLeft.Y - 14)
                        espObj.NameTag.Text = string.format("%s [%dm] (%.1f HP)", ent.player.DisplayName or ent.player.Name, dist, hp)
                        espObj.NameTag.Visible = true
                    elseif espObj.NameTag then espObj.NameTag.Visible = false end
                    if self.Config.ESPTracers and espObj.Tracer then
                        local screenBottom = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
                        local targetPt = Vector2.new(screenPos.X, screenPos.Y)
                        local tracerDelta = targetPt - screenBottom
                        local tracerDist = tracerDelta.Magnitude
                        local tracerAngle = math.atan2(tracerDelta.Y, tracerDelta.X)
                        espObj.Tracer.Position = UDim2.fromOffset(screenBottom.X, screenBottom.Y)
                        espObj.Tracer.Size = UDim2.fromOffset(tracerDist, 1.5)
                        espObj.Tracer.Rotation = math.deg(tracerAngle)
                        espObj.Tracer.Visible = true
                    elseif espObj.Tracer then espObj.Tracer.Visible = false end
                else
                    self:HideESPObject(espObj)
                end
            end
        end
    end
    for id, obj in pairs(self.ESPObjects) do
        if not activeIds[id] then
            self:DestroyESPObject(obj)
            self.ESPObjects[id] = nil
        end
    end
end

function KitPvP:CreateESPDrawing()
    local container = self.ESPContainer
    if not container then return {} end
    local box = Instance.new("Frame")
    box.BackgroundTransparency = 1
    box.BorderSizePixel = 0
    box.Visible = false
    box.Parent = container
    local stroke = Instance.new("UIStroke")
    stroke.Color = Theme.Primary
    stroke.Transparency = 0.2
    stroke.Thickness = 1.2
    stroke.Parent = box
    local hpContainer = Instance.new("Frame")
    hpContainer.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    hpContainer.BackgroundTransparency = 0.3
    hpContainer.BorderSizePixel = 0
    hpContainer.Visible = false
    hpContainer.Parent = container
    local hpFill = Instance.new("Frame")
    hpFill.BackgroundColor3 = Theme.Green
    hpFill.BorderSizePixel = 0
    hpFill.Parent = hpContainer
    local name = Instance.new("TextLabel")
    name.BackgroundTransparency = 1
    name.TextColor3 = Theme.OnSurface
    name.Font = Enum.Font.GothamBold
    name.TextSize = 11
    name.TextStrokeTransparency = 0.4
    name.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    name.AnchorPoint = Vector2.new(0.5, 0.5)
    name.Visible = false
    name.Parent = container
    local tracer = Instance.new("Frame")
    tracer.AnchorPoint = Vector2.new(0, 0.5)
    tracer.BackgroundColor3 = Theme.Primary
    tracer.BackgroundTransparency = 0.4
    tracer.BorderSizePixel = 0
    tracer.Visible = false
    tracer.Parent = container
    return { Box = box, HpBarContainer = hpContainer, HpBarFill = hpFill, NameTag = name, Tracer = tracer }
end

function KitPvP:HideESPObject(obj)
    if not obj then return end
    if obj.Box then obj.Box.Visible = false end
    if obj.HpBarContainer then obj.HpBarContainer.Visible = false end
    if obj.NameTag then obj.NameTag.Visible = false end
    if obj.Tracer then obj.Tracer.Visible = false end
end

function KitPvP:DestroyESPObject(obj)
    if not obj then return end
    if obj.Box then pcall(function() obj.Box:Destroy() end) end
    if obj.HpBarContainer then pcall(function() obj.HpBarContainer:Destroy() end) end
    if obj.NameTag then pcall(function() obj.NameTag:Destroy() end) end
    if obj.Tracer then pcall(function() obj.Tracer:Destroy() end) end
end

function KitPvP:CheckAutoEat()
    if not self.Config.AutoEat then return end
    if os.clock() - self.LastAutoEat < 1.0 then return end
    if self.LocalHealth > self.Config.EatThreshold then return end
    for slot = 1, 9 do
        local stack = InventoryController.getSelectedItemInfo(slot)
        if stack and stack.id then
            local id = tostring(stack.id):lower()
            if id:find("apple") or id:find("soup") or id:find("potion") or id:find("steak") or id:find("bread") then
                self.LastAutoEat = os.clock()
                local prevSlot = InventoryController.getSelectedSlot()
                InventoryController.selectSlot(slot)
                task.delay(0.4, function() InventoryController.selectSlot(prevSlot) end)
                break
            end
        end
    end
end

function KitPvP:StartLoops()
    table.insert(self.Connections, RunService.RenderStepped:Connect(function()
        self:UpdateFlight()
        self:UpdateMovementMods()
        self:UpdateChams()
        self:UpdateESP()
        local myPos = MovementController.getPosition()
        if myPos and self.PvPAlertBadge then
            local inPvP = myPos.Y <= Config.combat.pvpMaxHeight
            self.InPvPArea = inPvP
            if inPvP then
                self.PvPAlertBadge.Text = "PVP ZONE (ACTIVE)"
                self.PvPAlertBadge.TextColor3 = Theme.Danger
            else
                self.PvPAlertBadge.Text = "SPAWN SAFE (PASSIVE)"
                self.PvPAlertBadge.TextColor3 = Theme.Green
            end
        end
    end))
    table.insert(self.Connections, RunService.Heartbeat:Connect(function()
        local now = os.clock()
        if self.Config.KillAura then
            local auraInterval = 1 / math.max(1, self.Config.AuraCPS)
            if now - self.LastAuraAttack >= auraInterval then
                local targets = self:GetValidTargets()
                if #targets > 0 then
                    self.LastAuraAttack = now
                    self:ExecuteAuraAttack(targets[1].entity)
                end
            end
        end
        if self.Config.AutoClicker and AttackFunction then
            local clickInterval = 1 / math.max(1, self.Config.AutoClickerCPS)
            if now - self.LastAutoClick >= clickInterval then
                if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                    self.LastAutoClick = now
                    pcall(function() AttackFunction(nil) end)
                end
            end
        end
        self:CheckAutoEat()
    end))
    pcall(function()
        table.insert(self.Connections, Network.Connect("server_health", function(hp, absorption, maxHp)
            if type(hp) == "number" then self.LocalHealth = hp end
            if type(maxHp) == "number" then self.LocalMaxHealth = maxHp end
        end))
    end)
    table.insert(self.Connections, UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe or UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == Enum.KeyCode.Insert then
            self:ToggleUI()
        elseif input.KeyCode == Enum.KeyCode.F then
            self.Config.Fly = not self.Config.Fly
            if self.FlyToggleRef then
                self.FlyToggleRef.Set(self.Config.Fly)
            end
        end
    end))
end

local function MakeRounded(obj, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = obj
    return corner
end

local function MakeStroke(obj, color, trans, thick)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Transparency = trans or 0.8
    stroke.Thickness = thick or 1
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = obj
    return stroke
end

function KitPvP:BuildUI()
    local targetParent = LocalPlayer:WaitForChild("PlayerGui")
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "KitPvP_Suite_" .. math.random(1000, 9999)
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = targetParent
    self.ScreenGui = screenGui
    local espContainer = Instance.new("Frame")
    espContainer.Name = "ESPContainer"
    espContainer.Size = UDim2.fromScale(1, 1)
    espContainer.BackgroundTransparency = 1
    espContainer.Parent = screenGui
    self.ESPContainer = espContainer
    local pvpBadge = Instance.new("TextLabel")
    pvpBadge.Name = "PvPZoneBadge"
    pvpBadge.Position = UDim2.new(0.5, 0, 0, 18)
    pvpBadge.AnchorPoint = Vector2.new(0.5, 0)
    pvpBadge.Size = UDim2.fromOffset(210, 26)
    pvpBadge.BackgroundColor3 = Theme.Surface
    pvpBadge.BackgroundTransparency = 0.35
    pvpBadge.TextColor3 = Theme.Green
    pvpBadge.Font = Enum.Font.GothamBold
    pvpBadge.TextSize = 12
    pvpBadge.Text = "SPAWN SAFE (PASSIVE)"
    pvpBadge.Parent = screenGui
    MakeRounded(pvpBadge, 8)
    MakeStroke(pvpBadge, Theme.BorderSubtle, 0.85, 1)
    self.PvPAlertBadge = pvpBadge
    local ui = LiquidGlass.new({
        Title = "1.8 KIT PVP",
        Subtitle = "Combat & Utility - v" .. self.Version,
        Keybind = Enum.KeyCode.RightShift,
        Size = UDim2.fromOffset(720, 490),
    })
    self.UI = ui
    self.Main = ui.Main
    self.Shadow = ui.Shadow
    ui:OnUnload(function()
        if self.UI == ui then self.UI = nil end
        self:Unload()
    end)

    local tabs = {
        Combat = ui:CreateTab("Combat", "swords"),
        Movement = ui:CreateTab("Movement", "move"),
        Visuals = ui:CreateTab("Visuals (ESP)", "eye"),
        Utility = ui:CreateTab("Utility & Kits", "apple"),
    }
    self.TabFrames = {}
    for name, tab in pairs(tabs) do
        self.TabFrames[name] = tab.Page
    end
    self:PopulateCombatTab(tabs.Combat)
    self:PopulateMovementTab(tabs.Movement)
    self:PopulateVisualsTab(tabs.Visuals)
    self:PopulateUtilityTab(tabs.Utility)
    tabs.Combat:Select()
end

function KitPvP:PopulateCombatTab(tab)
    tab:AddSection("Aura & Aim")
    tab:AddToggle("KillAura", self.Config.KillAura, function(v) self.Config.KillAura = v end, "KillAura")
    tab:AddSlider("Aura Reach", 3.0, 12.0, self.Config.AuraRange, function(v) self.Config.AuraRange = v end, "AuraRange", { Step = 0.1, Suffix = " blocks" })
    tab:AddSlider("Aura CPS", 4, 20, self.Config.AuraCPS, function(v) self.Config.AuraCPS = v end, "AuraCPS", { Step = 0.1, Suffix = " CPS" })
    tab:AddToggle("Silent Aim", self.Config.SilentAim, function(v) self.Config.SilentAim = v end, "SilentAim")
    tab:AddToggle("Snap Aim", self.Config.SnapAim, function(v) self.Config.SnapAim = v end, "SnapAim")

    tab:AddSection("Reach & Attack Timing")
    tab:AddToggle("Reach Expander", self.Config.Reach, function(v) self.Config.Reach = v CombatController.setReach(v and self.Config.CustomReach or OriginalReach) end, "Reach")
    tab:AddSlider("Custom Reach", 3.0, 10.0, self.Config.CustomReach, function(v) self.Config.CustomReach = v if self.Config.Reach then CombatController.setReach(v) end end, "CustomReach", { Step = 0.1, Suffix = " blocks" })
    tab:AddToggle("NoSlow / Sprint Keep", self.Config.NoSlow, function(v) self.Config.NoSlow = v self:ApplyNoSlowHook() end, "NoSlow")
    tab:AddToggle("AutoClicker", self.Config.AutoClicker, function(v) self.Config.AutoClicker = v end, "AutoClicker")
    tab:AddSlider("AutoClicker CPS", 6, 20, self.Config.AutoClickerCPS, function(v) self.Config.AutoClickerCPS = v end, "AutoClickerCPS", { Step = 0.1, Suffix = " CPS" })
end

function KitPvP:PopulateMovementTab(tab)
    tab:AddSection("Knockback")
    tab:AddToggle("Anti-Knockback", self.Config.AntiKnockback, function(v) self.Config.AntiKnockback = v end, "AntiKnockback")
    tab:AddSlider("Horizontal Knockback", 0, 100, self.Config.VelocityHorizontal, function(v) self.Config.VelocityHorizontal = v end, "VelocityHorizontal", { Step = 0.1, Suffix = "%" })
    tab:AddSlider("Vertical Knockback", 0, 100, self.Config.VelocityVertical, function(v) self.Config.VelocityVertical = v end, "VelocityVertical", { Step = 0.1, Suffix = "%" })

    tab:AddSection("Sprint, Speed & Flight")
    tab:AddToggle("Auto Sprint", self.Config.AutoSprint, function(v) self.Config.AutoSprint = v end, "AutoSprint")
    tab:AddToggle("Speed / Bhop Boost", self.Config.Speed, function(v) self.Config.Speed = v end, "Speed")
    tab:AddSlider("Speed Multiplier", 1.0, 2.5, self.Config.SpeedMultiplier, function(v) self.Config.SpeedMultiplier = v end, "SpeedMultiplier", { Step = 0.1, Suffix = "x" })
    self.FlyToggleRef = tab:AddToggle("3D Flight [Hotkey: F]", self.Config.Fly, function(v) self.Config.Fly = v end, "Fly")
    tab:AddSlider("Flight Speed", 10, 80, self.Config.FlySpeed, function(v) self.Config.FlySpeed = v end, "FlySpeed", { Step = 0.1 })
end

function KitPvP:PopulateVisualsTab(tab)
    tab:AddSection("Player ESP")
    tab:AddToggle("Player 2D Boxes (ESP)", self.Config.ESPBoxes, function(v) self.Config.ESPBoxes = v end, "ESPBoxes")
    tab:AddToggle("Health Bars & HP (ESP)", self.Config.ESPHealth, function(v) self.Config.ESPHealth = v end, "ESPHealth")
    tab:AddToggle("Name & Distance Tags", self.Config.ESPNames, function(v) self.Config.ESPNames = v end, "ESPNames")
    tab:AddToggle("Tracers", self.Config.ESPTracers, function(v) self.Config.ESPTracers = v end, "ESPTracers")
    tab:AddSection("Highlights")
    tab:AddToggle("Chams / Acrylic Glow", self.Config.Chams, function(v)
        self.Config.Chams = v
        if not v then
            for _, hl in pairs(self.Highlights) do pcall(function() hl:Destroy() end) end
            self.Highlights = {}
        end
    end, "Chams")
end

function KitPvP:PopulateUtilityTab(tab)
    tab:AddSection("Food & Hotbar")
    tab:AddToggle("Auto Golden Apple / Pot", self.Config.AutoEat, function(v) self.Config.AutoEat = v end, "AutoEat")
    tab:AddSlider("AutoEat HP Threshold", 4, 18, self.Config.EatThreshold, function(v) self.Config.EatThreshold = v end, "EatThreshold", { Step = 0.1, Suffix = " HP" })
    tab:AddButton("Select Hotbar Slot 1 (Sword)", function() InventoryController.selectSlot(1) end)
    tab:AddButton("Select Hotbar Slot 2 (Apples/Pots)", function() InventoryController.selectSlot(2) end)
    tab:AddSection("Interface")
    tab:AddLabel("Menu: [RightShift] or [Insert] | Flight: [F]")
    tab:AddButton("Unload Script", function() self:Unload() end)
end

function KitPvP:ToggleUI()
    if self.UI then self.UI:Toggle() end
end

function KitPvP:Unload()
    if self._Unloaded then return end
    self._Unloaded = true
    for _, conn in ipairs(self.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    self.Connections = {}
    pcall(function() CombatController.setReach(OriginalReach) end)
    pcall(function() MovementController.applyAttackSlowdown = OriginalApplyAttackSlowdown end)
    self:UnhookVelocitySignals()
    for _, hl in pairs(self.Highlights) do pcall(function() hl:Destroy() end) end
    self.Highlights = {}
    for _, obj in pairs(self.ESPObjects) do self:DestroyESPObject(obj) end
    self.ESPObjects = {}
    if self.UI then
        local ui = self.UI
        self.UI = nil
        pcall(function() ui:Unload() end)
    end
    self.Main = nil
    self.Shadow = nil
    if self.ScreenGui then
        pcall(function() self.ScreenGui:Destroy() end)
        self.ScreenGui = nil
    end
    if getgenv and getgenv()._KitPvPInstance == self then
        getgenv()._KitPvPInstance = nil
    end
    print("[1.8 KIT PVP] Suite successfully unloaded.")
end

KitPvP:HookVelocitySignals()
KitPvP:ApplyNoSlowHook()
if KitPvP.Config.Reach then
    CombatController.setReach(KitPvP.Config.CustomReach)
end
KitPvP:BuildUI()
KitPvP:StartLoops()
if getgenv then
    getgenv()._KitPvPInstance = KitPvP
end
print(string.format("[1.8 KIT PVP] Suite v%s initialized! Menu: [RightShift] | Fly: [F]", KitPvP.Version))
return KitPvP
