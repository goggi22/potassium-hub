--[[
    ══════════════════════════════════════════════════════════════════════════════════
    LUCKY ISLANDS (Place ID: 18134283205) — ULTIMATE UTILITY & HUB MODULE
    ══════════════════════════════════════════════════════════════════════════════════
    Target Game : Lucky Islands (Roblox ID: 18134283205)
    Platform    : Potassium Executor / RPC Suite
    Design      : Liquid Glass × Material Design 3 (MD3) + Headless Hub Bridge
    
    Architecture:
      • Dual-Mode:
        1. Standalone Execution: Spawns a full translucent acrylic GUI with animations.
        2. Hub Integration: Returns a modular API table (`LuckyIslands`) & sets
           `getgenv().LuckyIslands` so it can be mounted into any external hub tab.
      • Reversible Engine & Remote Endpoints:
        - NetworkUtility: ReplicatedStorage.Shared.Utilities.NetworkUtility
        - BlockUtility  : ReplicatedStorage.Shared.Utilities.BlockUtility
        - Drops System  : workspace.Drops
        - Islands Map   : workspace.Map.PlacedBlocks.Islands (Lucky Blocks & Purple Lucky Blocks)
        - Lava Level    : workspace.Map.Lava (Y ~44.8)
    ══════════════════════════════════════════════════════════════════════════════════
]]

-- ─────────────────────────────────────────────────────────────────────────────
-- CLEAN EXISTING INSTANCE
-- ─────────────────────────────────────────────────────────────────────────────
if getgenv and getgenv()._LuckyIslandsInstance then
    pcall(function()
        getgenv()._LuckyIslandsInstance:Unload()
    end)
    getgenv()._LuckyIslandsInstance = nil
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ─────────────────────────────────────────────────────────────────────────────
-- RESOLVE REVERSED MODULES & REMOTES
-- ─────────────────────────────────────────────────────────────────────────────
local NetworkUtility
pcall(function()
    NetworkUtility = require(ReplicatedStorage.Shared.Utilities.NetworkUtility)
end)

local BlockUtility
pcall(function()
    BlockUtility = require(ReplicatedStorage.Shared.Utilities.BlockUtility)
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- LIQUID GLASS & MD3 THEME TOKENS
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

-- ─────────────────────────────────────────────────────────────────────────────
-- ENGINE CORE MODULE TABLE
-- ─────────────────────────────────────────────────────────────────────────────
local LuckyIslands = {
    Version = "2.1.0",
    PlaceId = 18134283205,
    Connections = {},
    DropESPObjects = {},
    PlayerESPObjects = {},
    LuckyBlockESPObjects = {},
    
    -- Config State
    Config = {
        -- Movement & Flight
        Fly = false,
        FlySpeed = 55,
        AntiVoid = true,
        AntiVoidThreshold = 52,

        -- Visuals
        DropESP = false,
        PlayerESP = false,
        LuckyBlockESP = false,
        PlayerChams = false,
        
        -- Automation
        AutoLuckyBlock = false,
        LuckyBlockRange = 25,
        AutoLoot = false,
        LootRange = 25,
        
        -- Combat
        KillAura = false,
        AuraRange = 16,
        AuraDelay = 0.25,
        CriticalHits = true,
        
        MaxDistance = 800
    },
    
    LastAuraAttack = 0,
    BreakingBlock = nil,
    FlyToggleRef = nil,
    Visible = true
}

-- ─────────────────────────────────────────────────────────────────────────────
-- UTILITY FUNCTIONS
-- ─────────────────────────────────────────────────────────────────────────────
local function MakeRounded(instance, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = instance
    return corner
end

local function MakeStroke(instance, color, trans, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = color or Theme.RimLight
    stroke.Transparency = trans or Theme.RimLightTrans
    stroke.Thickness = thickness or 1
    stroke.Parent = instance
    return stroke
end

local function GetCharacterRoot(char)
    if not char then return nil end
    return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso")
end

-- ─────────────────────────────────────────────────────────────────────────────
-- DATA & REWARD ACTIONS (REVERSED VIA NETWORK UTILITY)
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:GetData()
    if not NetworkUtility then return nil end
    local ok, res = pcall(function()
        return NetworkUtility.InvokeFunction("GetData")
    end)
    return ok and res or nil
end

function LuckyIslands:ClaimDaily()
    if not NetworkUtility then return false end
    local ok = pcall(function()
        NetworkUtility.FireEvent("DailyReward", "Claim")
    end)
    return ok
end

function LuckyIslands:ClaimGroup()
    if not NetworkUtility then return false end
    local ok = pcall(function()
        NetworkUtility.FireEvent("GroupReward", "Claim")
    end)
    return ok
end

-- ─────────────────────────────────────────────────────────────────────────────
-- FLIGHT & MOVEMENT SUBSYSTEM
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:SetFly(enabled)
    if self.Config.Fly == enabled then return end
    self.Config.Fly = enabled
    if self.FlyToggleRef then
        self.FlyToggleRef.Set(enabled, true)
    end

    local char = LocalPlayer.Character
    local root = GetCharacterRoot(char)
    local hum = char and char:FindFirstChild("Humanoid")
    if not enabled and root then
        root.AssemblyLinearVelocity = Vector3.zero
    end
    if hum then
        hum.PlatformStand = false
    end
end

function LuckyIslands:UpdateFlight()
    if not self.Config.Fly then return end

    local char = LocalPlayer.Character
    local root = GetCharacterRoot(char)
    local hum = char and char:FindFirstChild("Humanoid")
    if not root or not hum then return end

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

function LuckyIslands:RunAntiVoid()
    if not self.Config.AntiVoid or self.Config.Fly then return end

    local hrp = GetCharacterRoot(LocalPlayer.Character)
    if not hrp then return end

    -- Check if falling past safe height towards Lava (Y ~ 44.8)
    if hrp.Position.Y < self.Config.AntiVoidThreshold and hrp.AssemblyLinearVelocity.Y < -5 then
        -- Cancel downward momentum & spring up
        hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 75, hrp.AssemblyLinearVelocity.Z)
        
        -- Recovery step
        if hrp.Position.Y < (self.Config.AntiVoidThreshold - 5) then
            hrp.CFrame = hrp.CFrame + Vector3.new(0, 30, 0)
        end
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- ESP & RADAR SUBSYSTEMS
-- ─────────────────────────────────────────────────────────────────────────────
local function GetLootColor(name)
    local n = name:lower()
    if n:find("lucky") then
        return Theme.Gold
    elseif n:find("diamond") or n:find("sword") or n:find("bow") then
        return Theme.Diamond
    elseif n:find("storm") or n:find("frost") or n:find("purple") or n:find("void") then
        return Theme.Purple
    elseif n:find("potion") or n:find("regen") or n:find("apple") then
        return Theme.Green
    elseif n:find("tnt") or n:find("lava") then
        return Theme.Danger
    end
    return Theme.Common
end

function LuckyIslands:CreateDropESP(drop)
    if not drop or not drop:IsA("BasePart") then return end
    if self.DropESPObjects[drop] then return end

    local bill = Instance.new("BillboardGui")
    bill.Name = "DropTag"
    bill.Adornee = drop
    bill.Size = UDim2.fromOffset(130, 24)
    bill.AlwaysOnTop = true
    bill.ResetOnSpawn = false
    bill.MaxDistance = self.Config.MaxDistance
    bill.Parent = drop

    local tag = Instance.new("Frame")
    tag.Size = UDim2.fromScale(1, 1)
    tag.BackgroundColor3 = Theme.Surface
    tag.BackgroundTransparency = 0.25
    tag.Parent = bill
    MakeRounded(tag, 6)

    local col = GetLootColor(drop.Name)
    MakeStroke(tag, col, 0.4, 1)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1, 1)
    lbl.BackgroundTransparency = 1
    lbl.Text = drop.Name
    lbl.TextColor3 = col
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 10
    lbl.Parent = tag

    self.DropESPObjects[drop] = bill
end

function LuckyIslands:ClearDropESP()
    for drop, bill in pairs(self.DropESPObjects) do
        if bill and bill.Parent then bill:Destroy() end
    end
    self.DropESPObjects = {}
end

function LuckyIslands:UpdateDropESP()
    local dropsFolder = workspace:FindFirstChild("Drops")
    if not dropsFolder or not self.Config.DropESP then
        self:ClearDropESP()
        return
    end

    local hrp = GetCharacterRoot(LocalPlayer.Character)
    for _, drop in ipairs(dropsFolder:GetChildren()) do
        if drop:IsA("BasePart") then
            if not self.DropESPObjects[drop] then
                self:CreateDropESP(drop)
            else
                local bill = self.DropESPObjects[drop]
                local lbl = bill:FindFirstChild("TextLabel", true)
                if lbl and hrp then
                    local dist = math.floor((hrp.Position - drop.Position).Magnitude)
                    lbl.Text = string.format("%s [%dm]", drop.Name, dist)
                end
            end
        end
    end
end

-- Lucky Block ESP
function LuckyIslands:CreateLuckyBlockESP(block)
    if not block or self.LuckyBlockESPObjects[block] then return end

    local part = block:IsA("BasePart") and block or block:FindFirstChildWhichIsA("BasePart", true)
    if not part then return end

    local bill = Instance.new("BillboardGui")
    bill.Name = "LuckyTag"
    bill.Adornee = part
    bill.Size = UDim2.fromOffset(110, 22)
    bill.AlwaysOnTop = true
    bill.ResetOnSpawn = false
    bill.MaxDistance = self.Config.MaxDistance
    bill.Parent = part

    local tag = Instance.new("Frame")
    tag.Size = UDim2.fromScale(1, 1)
    tag.BackgroundColor3 = Theme.Surface
    tag.BackgroundTransparency = 0.25
    tag.Parent = bill
    MakeRounded(tag, 6)

    local isPurple = block.Name:find("Purple") ~= nil
    local col = isPurple and Theme.Purple or Theme.Gold
    MakeStroke(tag, col, 0.35, 1)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1, 1)
    lbl.BackgroundTransparency = 1
    lbl.Text = isPurple and "★ Purple Lucky" or "★ Lucky Block"
    lbl.TextColor3 = col
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 10
    lbl.Parent = tag

    self.LuckyBlockESPObjects[block] = bill
end

function LuckyIslands:ClearLuckyBlockESP()
    for block, bill in pairs(self.LuckyBlockESPObjects) do
        if bill and bill.Parent then bill:Destroy() end
    end
    self.LuckyBlockESPObjects = {}
end

function LuckyIslands:UpdateLuckyBlockESP()
    if not self.Config.LuckyBlockESP then
        self:ClearLuckyBlockESP()
        return
    end

    local pb = workspace.Map:FindFirstChild("PlacedBlocks")
    if not pb then return end

    local hrp = GetCharacterRoot(LocalPlayer.Character)
    for _, block in ipairs(pb:GetDescendants()) do
        if block:IsA("Model") and block.Name:find("Lucky Block") then
            if not self.LuckyBlockESPObjects[block] then
                self:CreateLuckyBlockESP(block)
            else
                local bill = self.LuckyBlockESPObjects[block]
                local lbl = bill:FindFirstChild("TextLabel", true)
                if lbl and hrp then
                    local pivot = block:GetPivot().Position
                    local dist = math.floor((hrp.Position - pivot).Magnitude)
                    local isPurple = block.Name:find("Purple") ~= nil
                    lbl.Text = string.format("%s [%dm]", isPurple and "★ Purple" or "★ Lucky", dist)
                end
            end
        end
    end
end

-- Player ESP & Chams
function LuckyIslands:CreatePlayerESP(plr)
    if plr == LocalPlayer then return end
    if self.PlayerESPObjects[plr] then return end

    local function Attach(char)
        local root = char:WaitForChild("HumanoidRootPart", 5)
        local hum = char:WaitForChild("Humanoid", 5)
        if not root or not hum then return end

        local bill = Instance.new("BillboardGui")
        bill.Name = "PlayerTag"
        bill.Adornee = root
        bill.Size = UDim2.fromOffset(130, 32)
        bill.AlwaysOnTop = true
        bill.MaxDistance = self.Config.MaxDistance
        bill.Parent = root

        local tag = Instance.new("Frame")
        tag.Size = UDim2.fromScale(1, 1)
        tag.BackgroundColor3 = Theme.Surface
        tag.BackgroundTransparency = 0.3
        tag.Parent = bill
        MakeRounded(tag, 6)
        MakeStroke(tag, Theme.Primary, 0.5, 1)

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Size = UDim2.new(1, 0, 0.55, 0)
        nameLbl.BackgroundTransparency = 1
        nameLbl.Text = plr.DisplayName or plr.Name
        nameLbl.TextColor3 = Theme.OnSurface
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextSize = 10
        nameLbl.Parent = tag

        local hpLbl = Instance.new("TextLabel")
        hpLbl.Size = UDim2.new(1, 0, 0.45, 0)
        hpLbl.Position = UDim2.new(0, 0, 0.55, 0)
        hpLbl.BackgroundTransparency = 1
        hpLbl.Text = string.format("%d HP", math.floor(hum.Health))
        hpLbl.TextColor3 = Theme.Green
        hpLbl.Font = Enum.Font.GothamMedium
        hpLbl.TextSize = 9
        hpLbl.Parent = tag

        -- Chams Highlight
        local hl = nil
        if self.Config.PlayerChams then
            hl = Instance.new("Highlight")
            hl.Name = "PlayerCham"
            hl.Adornee = char
            hl.FillColor = Theme.Primary
            hl.FillTransparency = 0.55
            hl.OutlineColor = Theme.RimLight
            hl.OutlineTransparency = 0.2
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = char
        end

        self.PlayerESPObjects[plr] = {
            Gui = bill,
            Hp = hpLbl,
            Root = root,
            Hum = hum,
            Highlight = hl
        }
    end

    if plr.Character then Attach(plr.Character) end
    plr.CharacterAdded:Connect(Attach)
end

function LuckyIslands:ClearPlayerESP()
    for plr, data in pairs(self.PlayerESPObjects) do
        if data.Gui and data.Gui.Parent then data.Gui:Destroy() end
        if data.Highlight and data.Highlight.Parent then data.Highlight:Destroy() end
    end
    self.PlayerESPObjects = {}
end

-- ─────────────────────────────────────────────────────────────────────────────
-- AUTOMATION: AUTO LUCKY BLOCK BREAKER
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:FindNearestLuckyBlock()
    local hrp = GetCharacterRoot(LocalPlayer.Character)
    if not hrp then return nil end

    local pb = workspace.Map:FindFirstChild("PlacedBlocks")
    if not pb then return nil end

    local closest, closestDist = nil, self.Config.LuckyBlockRange
    for _, block in ipairs(pb:GetDescendants()) do
        if block:IsA("Model") and block.Name:find("Lucky Block") then
            local pos = block:GetPivot().Position
            local d = (hrp.Position - pos).Magnitude
            if d < closestDist then
                closest = block
                closestDist = d
            end
        end
    end
    return closest
end

function LuckyIslands:BreakLuckyBlock(block)
    if not block or not NetworkUtility then return end
    if self.BreakingBlock == block then return end
    self.BreakingBlock = block

    task.spawn(function()
        pcall(function()
            -- 1. StartBreak event
            NetworkUtility.FireEvent("BlockAction", {
                Kind = "StartBreak",
                Block = block
            })

            -- 2. Wait authoritative break threshold (0.42s)
            task.wait(0.42)

            -- 3. Confirm Break event
            NetworkUtility.FireEvent("BlockAction", {
                Kind = "Break",
                Block = block
            })
        end)
        task.wait(0.1)
        self.BreakingBlock = nil
    end)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- AUTOMATION: AUTO LOOT (DROP VACUUM)
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:CollectNearbyDrops()
    local hrp = GetCharacterRoot(LocalPlayer.Character)
    if not hrp then return end

    local dropsFolder = workspace:FindFirstChild("Drops")
    if not dropsFolder then return end

    for _, drop in ipairs(dropsFolder:GetChildren()) do
        if drop:IsA("BasePart") then
            local dist = (hrp.Position - drop.Position).Magnitude
            if dist <= self.Config.LootRange then
                pcall(function()
                    firetouchinterest(hrp, drop, 0)
                    task.wait()
                    firetouchinterest(hrp, drop, 1)
                end)
            end
        end
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- COMBAT: PACKET KILL AURA
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:FindAuraTarget()
    local hrp = GetCharacterRoot(LocalPlayer.Character)
    if not hrp then return nil end

    local closest, closestDist = nil, self.Config.AuraRange
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local targetHrp = GetCharacterRoot(plr.Character)
            local hum = plr.Character:FindFirstChild("Humanoid")
            if targetHrp and hum and hum.Health > 0 then
                local dist = (hrp.Position - targetHrp.Position).Magnitude
                if dist < closestDist then
                    closest = plr
                    closestDist = dist
                end
            end
        end
    end
    return closest
end

function LuckyIslands:RunCombatAura()
    if not NetworkUtility or not self.Config.KillAura then return end
    if os.clock() - self.LastAuraAttack < self.Config.AuraDelay then return end

    local target = self:FindAuraTarget()
    if not target then return end

    self.LastAuraAttack = os.clock()

    local hrp = GetCharacterRoot(LocalPlayer.Character)
    local isMidAir = hrp and math.abs(hrp.AssemblyLinearVelocity.Y) > 1

    pcall(function()
        NetworkUtility.FireEvent("CombatAction", {
            Kind = "Attack",
            Target = target,
            Critical = self.Config.CriticalHits or isMidAir
        })
    end)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- MAIN LOOP BINDINGS
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:StartLoops()
    table.insert(self.Connections, RunService.RenderStepped:Connect(function()
        -- 3D Flight
        self:UpdateFlight()

        -- Anti-Void Protection
        self:RunAntiVoid()

        -- Visuals
        if self.Config.DropESP then
            self:UpdateDropESP()
        end
        if self.Config.LuckyBlockESP then
            self:UpdateLuckyBlockESP()
        end
        if self.Config.PlayerESP then
            local myHrp = GetCharacterRoot(LocalPlayer.Character)
            for plr, data in pairs(self.PlayerESPObjects) do
                if data.Root and data.Hum and myHrp and data.Gui.Parent then
                    local dist = math.floor((myHrp.Position - data.Root.Position).Magnitude)
                    local hp = math.floor(data.Hum.Health)
                    data.Hp.Text = string.format("%d HP • %dm", hp, dist)
                    data.Hp.TextColor3 = hp > 50 and Theme.Green or (hp > 25 and Theme.Gold or Theme.Danger)
                end
            end
        end

        -- Combat Aura
        self:RunCombatAura()
    end))

    -- Heartbeat for block breaking and loot vacuuming
    table.insert(self.Connections, RunService.Heartbeat:Connect(function()
        if self.Config.AutoLuckyBlock and not self.BreakingBlock then
            local nearest = self:FindNearestLuckyBlock()
            if nearest then
                self:BreakLuckyBlock(nearest)
            end
        end

        if self.Config.AutoLoot then
            self:CollectNearbyDrops()
        end
    end))
end

-- ─────────────────────────────────────────────────────────────────────────────
-- STANDALONE UI BUILDER (SHARED POTASSIUM UI)
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:BuildStandaloneUI()
    local LiquidGlass = getgenv().PotassiumUI
    if not LiquidGlass then
        local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"
        url = url .. "?t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
        LiquidGlass = loadstring(game:HttpGet(url))()
    end

    local hub = LiquidGlass.new({
        Title = "LUCKY ISLANDS SUITE",
        Subtitle = "Flight Edition | Potassium",
        Keybind = Enum.KeyCode.RightShift,
        Size = UDim2.fromOffset(620, 380)
    })
    self.Hub = hub
    self.ScreenGui = hub.ScreenGui
    self.Main = hub.Main
    self.Shadow = hub.Shadow
    self.Visible = hub.Visible

    hub:OnUnload(function()
        self.Hub = nil
        self.ScreenGui = nil
        self:Unload()
    end)

    table.insert(self.Connections, hub.Main:GetPropertyChangedSignal("Visible"):Connect(function()
        self.Visible = hub.Main.Visible
    end))

    -- Modal cursor unlocker
    local cursorModal = Instance.new("TextButton")
    cursorModal.Name = "CursorModalRelease"
    cursorModal.Size = UDim2.new(0, 0, 0, 0)
    cursorModal.BackgroundTransparency = 1
    cursorModal.Text = ""
    cursorModal.Modal = true
    cursorModal.Parent = hub.Main

    local function CreateTab(name, iconChar)
        local tab = hub:CreateTab(name, iconChar)

        function tab:AddInfoRow(labelText, initialVal)
            local label = self:AddLabel(labelText .. ": " .. tostring(initialVal or "—"))
            return {
                Set = function(newVal) label.Text = labelText .. ": " .. tostring(newVal) end
            }
        end

        return tab
    end

    -- ================================================================
    -- TAB 1: MOVEMENT & 3D FLIGHT
    -- ================================================================
    local tabMove = CreateTab("Movement", "🚀")

    tabMove:AddSection("Camera Flight")
    local syncingFlyToggle = false
    local flyToggle = tabMove:AddToggle("3D Camera Flight [Key: F]", self.Config.Fly, function(v)
        if syncingFlyToggle then return end
        self:SetFly(v)
        self:Notify("Flight", v and string.format("Flight ON (%d studs/s). [WASD + Space/Shift]", self.Config.FlySpeed) or "Flight OFF.", 2)
    end)
    self.FlyToggleRef = {
        Frame = flyToggle.Frame,
        Get = flyToggle.Get,
        Set = function(value, silent)
            if flyToggle.Get() == value then return end
            syncingFlyToggle = silent == true
            flyToggle.Set(value)
            syncingFlyToggle = false
        end
    }

    local rowFlySpeed = tabMove:AddInfoRow("Current Flight Speed", tostring(self.Config.FlySpeed) .. " studs/s")

    tabMove:AddButton("Speed: Normal (55 studs/s)", function()
        self.Config.FlySpeed = 55
        rowFlySpeed.Set("55 studs/s")
        self:Notify("Flight Speed", "Set to 55 studs/s (standard cruise).", 2)
    end)

    tabMove:AddButton("Speed: Fast (85 studs/s)", function()
        self.Config.FlySpeed = 85
        rowFlySpeed.Set("85 studs/s")
        self:Notify("Flight Speed", "Set to 85 studs/s (rush).", 2)
    end)

    tabMove:AddButton("Speed: Hyper (125 studs/s)", function()
        self.Config.FlySpeed = 125
        rowFlySpeed.Set("125 studs/s")
        self:Notify("Flight Speed", "Set to 125 studs/s (hyper flight).", 2)
    end)

    tabMove:AddSection("Fall Protection")
    tabMove:AddToggle("Smart Anti-Void (Lava Bounce)", self.Config.AntiVoid, function(v)
        self.Config.AntiVoid = v
        self:Notify("Anti-Void", v and ("Safe threshold active at Y=" .. self.Config.AntiVoidThreshold) or "Anti-Void disabled.", 2)
    end)

    -- ================================================================
    -- TAB 2: VISUALS (RADAR & ESP)
    -- ================================================================
    local tabVisuals = CreateTab("Visuals", "🔍")

    tabVisuals:AddSection("Player Radar")
    tabVisuals:AddToggle("Survivor Player ESP", self.Config.PlayerESP, function(v)
        self.Config.PlayerESP = v
        if not v then
            self:ClearPlayerESP()
        else
            for _, plr in ipairs(Players:GetPlayers()) do
                self:CreatePlayerESP(plr)
            end
            self:Notify("Visuals", "Player ESP activated.", 2)
        end
    end)

    tabVisuals:AddToggle("Player Chams Highlight", self.Config.PlayerChams, function(v)
        self.Config.PlayerChams = v
        self:ClearPlayerESP()
        if self.Config.PlayerESP then
            for _, plr in ipairs(Players:GetPlayers()) do
                self:CreatePlayerESP(plr)
            end
        end
    end)

    tabVisuals:AddSection("World Radar")
    tabVisuals:AddToggle("Lucky Block ESP (Gold / Purple)", self.Config.LuckyBlockESP, function(v)
        self.Config.LuckyBlockESP = v
        if not v then
            self:ClearLuckyBlockESP()
        else
            self:Notify("Visuals", "Highlighting Lucky Blocks across islands.", 2)
        end
    end)

    tabVisuals:AddToggle("Dropped Loot Radar", self.Config.DropESP, function(v)
        self.Config.DropESP = v
        if not v then
            self:ClearDropESP()
        else
            self:Notify("Visuals", "Loot drop tracking active.", 2)
        end
    end)

    -- ================================================================
    -- TAB 3: AUTOMATION
    -- ================================================================
    local tabAuto = CreateTab("Auto", "⚡")

    tabAuto:AddSection("Lucky Blocks & Drops")
    tabAuto:AddToggle("Auto Break Lucky Blocks", self.Config.AutoLuckyBlock, function(v)
        self.Config.AutoLuckyBlock = v
        self:Notify("Automation", v and "Auto Lucky Block breaker active." or "Auto breaker disabled.", 2)
    end)

    tabAuto:AddToggle("Auto Loot / Drop Vacuum", self.Config.AutoLoot, function(v)
        self.Config.AutoLoot = v
        self:Notify("Automation", v and "Drop vacuum active." or "Drop vacuum disabled.", 2)
    end)

    tabAuto:AddButton("Break Nearest Lucky Block (Now)", function()
        local nearest = self:FindNearestLuckyBlock()
        if nearest then
            self:BreakLuckyBlock(nearest)
            self:Notify("Breaker", "Breaking block: " .. nearest.Name, 2)
        else
            self:Notify("Breaker", "No Lucky Block within range (" .. self.Config.LuckyBlockRange .. "m).", 2)
        end
    end)

    tabAuto:AddSection("Rewards")
    tabAuto:AddButton("Claim Daily & Group Rewards", function()
        self:ClaimDaily()
        self:ClaimGroup()
        self:Notify("Rewards", "Daily & Group claim events fired!", 3)
    end)

    -- ================================================================
    -- TAB 4: COMBAT
    -- ================================================================
    local tabCombat = CreateTab("Combat", "⚔")

    tabCombat:AddSection("Targeting")
    tabCombat:AddToggle("Packet Kill Aura", self.Config.KillAura, function(v)
        self.Config.KillAura = v
        self:Notify("Combat", v and "Combat Aura enabled." or "Combat Aura disabled.", 2)
    end)

    tabCombat:AddToggle("Always Critical Hits", self.Config.CriticalHits, function(v)
        self.Config.CriticalHits = v
    end)

    -- ================================================================
    -- TAB 5: HUB INTEGRATION & SETTINGS
    -- ================================================================
    local tabHub = CreateTab("Hub Bridge", "🔌")

    tabHub:AddSection("Hub Integration")
    tabHub:AddButton("Print Integration Code to Console", function()
        print([[
-- Lucky Islands Hub Integration Example:
local Lucky = getgenv().LuckyIslands or loadstring(readfile("lucky_islands.luau"))()

-- In your Hub Tab creation:
myTab:AddToggle("Flight (3D Camera)", false, function(v) Lucky:SetFly(v) end)
myTab:AddToggle("Anti-Void Guard", true, function(v) Lucky.Config.AntiVoid = v end)
myTab:AddToggle("Player ESP", false, function(v) Lucky.Config.PlayerESP = v end)
myTab:AddToggle("Lucky Block ESP", false, function(v) Lucky.Config.LuckyBlockESP = v end)
myTab:AddToggle("Auto Lucky Blocks", false, function(v) Lucky.Config.AutoLuckyBlock = v end)
myTab:AddToggle("Kill Aura", false, function(v) Lucky.Config.KillAura = v end)
myTab:AddButton("Claim Daily & Group", function() 
    Lucky:ClaimDaily() 
    Lucky:ClaimGroup() 
end)
        ]])
        self:Notify("Hub Bridge", "Integration code printed to console!", 3)
    end)

    tabHub:AddSection("Session")
    tabHub:AddButton("Unload & Remove Script", function()
        self:Unload()
    end)

    -- Keybind listeners
    table.insert(self.Connections, RunService.RenderStepped:Connect(function()
        if self.Visible then
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled = true
        end
    end))

    table.insert(self.Connections, UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe or UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == Enum.KeyCode.Insert then
            self:Toggle()
        elseif input.KeyCode == Enum.KeyCode.F then
            self:SetFly(not self.Config.Fly)
            self:Notify("Flight", self.Config.Fly and string.format("Flight ON (%d studs/s).", self.Config.FlySpeed) or "Flight OFF.", 1.5)
        end
    end))
end

-- ─────────────────────────────────────────────────────────────────────────────
-- SHARED NOTIFICATIONS
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:Notify(titleText, msgText, duration)
    if self.Hub then
        return self.Hub:Notify(titleText, msgText, duration)
    end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- TOGGLE & UNLOAD
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:Toggle()
    if not self.Hub then return end
    self.Hub:SetVisible(not self.Hub.Visible)
    self.Visible = self.Hub.Visible
    if self.Visible then
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        UserInputService.MouseIconEnabled = true
    end
end

function LuckyIslands:Unload()
    if self._Unloading then return end
    self._Unloading = true
    self:SetFly(false)

    for _, conn in ipairs(self.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    self.Connections = {}

    self:ClearDropESP()
    self:ClearPlayerESP()
    self:ClearLuckyBlockESP()

    if self.Hub then
        local hub = self.Hub
        self.Hub = nil
        hub:Unload()
    elseif self.ScreenGui then
        self.ScreenGui:Destroy()
    end
    self.ScreenGui = nil
    self.Main = nil
    self.Shadow = nil
    self.FlyToggleRef = nil
    self.Visible = false

    if getgenv then
        getgenv()._LuckyIslandsInstance = nil
    end
    self._Unloading = false
end

-- ─────────────────────────────────────────────────────────────────────────────
-- HUB INTEGRATION BRIDGE (MOUNT METHOD)
-- ─────────────────────────────────────────────────────────────────────────────
function LuckyIslands:Mount(customTab)
    if not customTab then return false end

    local function CallTab(methodName, ...)
        if type(customTab[methodName]) == "function" then
            return customTab[methodName](customTab, ...)
        end
        return nil
    end

    -- Flight & Movement
    CallTab("AddToggle", "3D Camera Flight [F]", self.Config.Fly, function(v)
        self:SetFly(v)
    end)

    CallTab("AddToggle", "Anti-Void Guard", self.Config.AntiVoid, function(v)
        self.Config.AntiVoid = v
    end)

    -- Visuals
    CallTab("AddToggle", "Player ESP", self.Config.PlayerESP, function(v)
        self.Config.PlayerESP = v
        if not v then self:ClearPlayerESP() else
            for _, plr in ipairs(Players:GetPlayers()) do self:CreatePlayerESP(plr) end
        end
    end)

    CallTab("AddToggle", "Lucky Block ESP", self.Config.LuckyBlockESP, function(v)
        self.Config.LuckyBlockESP = v
        if not v then self:ClearLuckyBlockESP() end
    end)

    CallTab("AddToggle", "Loot Drops ESP", self.Config.DropESP, function(v)
        self.Config.DropESP = v
        if not v then self:ClearDropESP() end
    end)

    -- Automation
    CallTab("AddToggle", "Auto Lucky Blocks", self.Config.AutoLuckyBlock, function(v)
        self.Config.AutoLuckyBlock = v
    end)

    CallTab("AddToggle", "Auto Loot / Vacuum", self.Config.AutoLoot, function(v)
        self.Config.AutoLoot = v
    end)

    -- Combat
    CallTab("AddToggle", "Kill Aura", self.Config.KillAura, function(v)
        self.Config.KillAura = v
    end)

    -- Actions
    CallTab("AddButton", "Claim Daily & Group Rewards", function()
        self:ClaimDaily()
        self:ClaimGroup()
    end)

    CallTab("AddButton", "Sweep Nearby Drops", function()
        self:CollectNearbyDrops()
    end)

    return true
end

-- ─────────────────────────────────────────────────────────────────────────────
-- INITIALIZATION
-- ─────────────────────────────────────────────────────────────────────────────
LuckyIslands:StartLoops()
LuckyIslands:BuildStandaloneUI()

if getgenv then
    getgenv()._LuckyIslandsInstance = LuckyIslands
    getgenv().LuckyIslands = LuckyIslands
end

LuckyIslands:Notify("Lucky Islands Suite", "Loaded v2.1.0 [Flight Edition]. [F] to Fly, [RShift] to toggle GUI.", 4)

return LuckyIslands
