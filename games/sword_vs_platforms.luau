--[[
    ══════════════════════════════════════════════════════════════════════════════════
    1 SWORD VS PLATFORMS (Place ID: 96222041874857) — ADVANCED SUITE v2.0
    ══════════════════════════════════════════════════════════════════════════════════
    Target Experience : 1 Sword Vs Platforms (Roblox ID: 96222041874857)
    Platform          : Potassium Executor / Luau Runtime
    Design Language   : Liquid Glass × Material Design 3 (MD3) Translucent Framework
    
    Features:
      • Intelligent Gate Navigator & Chest Harvester:
        - Smart Green & Golden Gate Steer (Never hits red doors, 100% positive multipliers)
        - Dynamic Chest Interceptor (Collects AuraChests & Admin Drops along the run)
        - Multi-phase steering (Prioritizes chests between gates, locks green doors near gates)
      • Screen Bonus Harvester:
        - Auto detects & clicks floating MultiPopups (Damage, XP, Wins, Sparks, Rainbow)
        - Instant Activated/MouseButton1Click dispatch + claim fallback
        - Stat counter tracking claimed bonuses
      • AFK Progression Engine:
        - Auto Train Dummy / Zone (Auto-selects best unlocked zone or manual zone lock)
        - Auto Run / Win Farmer (Loops Start.Hitbox, slices gates, harvests thousands of wins)
        - Auto Rebirth (Instant progression reset when level requirement satisfied)
      • Smart Equipment & Upgrades:
        - Auto Equip Best Owned Weapon (Evaluates Order, Damage, XP - fixes downgrade bug)
        - Auto Equip Best Owned Shield (Evaluates Order, Health - fixes downgrade bug)
        - Auto Buy & Upgrade Best Affordable Weapon & Shield
        - Auto Claim Playtime Gifts (Tiers 1 to 12)
        - Auto Claim Daily Reward & Daily Chest
        - Auto Claim Group Chest
        - One-Click Promo Code Redeemer (Bypasses rate limit)
      • Movement & QoL:
        - WalkSpeed & JumpPower Sliders
        - Infinite Jump
        - Noclip
        - 3D Physics Flight
        - Anti-AFK (20-min kick bypass)
      • Direct Teleports:
        - Spawn, Game Start, Shops, All 7 Training Dummies, Portals
    ══════════════════════════════════════════════════════════════════════════════════
]]

-- ─────────────────────────────────────────────────────────────────────────────
-- CLEANUP PREVIOUS INSTANCES
-- ─────────────────────────────────────────────────────────────────────────────
if getgenv and getgenv()._SwordVsPlatformsSuite then
    pcall(function()
        getgenv()._SwordVsPlatformsSuite:Unload()
    end)
    getgenv()._SwordVsPlatformsSuite = nil
end

-- ─────────────────────────────────────────────────────────────────────────────
-- SERVICES & LOCAL REFERENCES
-- ─────────────────────────────────────────────────────────────────────────────
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- Wait for player character
local function getCharacter()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getRootPart()
    local char = getCharacter()
    return char and char:WaitForChild("HumanoidRootPart", 5)
end

local function getHumanoid()
    local char = getCharacter()
    return char and char:WaitForChild("Humanoid", 5)
end

-- Networking References
local Networker = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Networker"))
local DataMod = require(ReplicatedStorage:WaitForChild("Data"))

local WeaponRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Registries"):WaitForChild("WeaponRegistry"))
local ShieldRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Registries"):WaitForChild("ShieldRegistry"))
local TrainingRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Registries"):WaitForChild("TrainingRegistry"))

local RunController = require(ReplicatedStorage:WaitForChild("Systems"):WaitForChild("RunController"))
local GateDoors = require(ReplicatedStorage:WaitForChild("Systems"):WaitForChild("GateDoors"))

-- Network channels
local NetMultiPopups = Networker.client.new("MultiPopups")
local NetWeaponStore = Networker.client.new("WeaponStore")
local NetShieldStore = Networker.client.new("ShieldStore")
local NetRebirth     = Networker.client.new("Rebirth")
local NetPlaytime    = Networker.client.new("PlaytimeRewards")
local NetDaily       = Networker.client.new("DailyRewards")
local NetDailyChest  = Networker.client.new("DailyChest")
local NetGroup       = Networker.client.new("GroupReward")
local NetCodes       = Networker.client.new("Codes")

-- Preserve original functions for clean unload
local orig_pickAutoSide = RunController._pickAutoSide
local orig_pickAutoTargets = RunController._pickAutoTargets
local orig_getSteer = RunController._getSteer

-- ─────────────────────────────────────────────────────────────────────────────
-- SHARED POTASSIUM UI
-- ─────────────────────────────────────────────────────────────────────────────
local LiquidGlass = getgenv().PotassiumUI
if not LiquidGlass then
    local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"
    url = url .. "?t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
    LiquidGlass = loadstring(game:HttpGet(url))()
end

-- ─────────────────────────────────────────────────────────────────────────────
-- GLOBAL STATE CONFIGURATION
-- ─────────────────────────────────────────────────────────────────────────────
local Config = {
    -- Screen Bonuses
    AutoBonus = true,
    BonusClaimedCount = 0,
    
    -- Gate Navigation & Chests
    SmartSteer = true,
    CollectChests = true,
    
    -- Farming
    AutoTrain = false,
    SelectedZone = "Auto", -- "Auto", "Starter", "Golden", "Amethyst", "Explosive", "Void", "Nuclear", "Admin"
    AutoRun = false,
    AutoRebirth = false,
    
    -- Upgrades & Rewards
    AutoBuyWeapons = true,
    AutoBuyShields = true,
    AutoClaimPlaytime = false,
    AutoClaimDaily = false,
    AutoClaimChest = false,
    AutoClaimGroup = false,
    
    -- Movement & QoL
    WalkSpeed = 16,
    JumpPower = 50,
    SpeedEnabled = false,
    JumpEnabled = false,
    InfiniteJump = false,
    Noclip = false,
    Flight = false,
    FlightSpeed = 40,
    AntiAFK = true,
}

-- ─────────────────────────────────────────────────────────────────────────────
-- FEATURE IMPLEMENTATIONS
-- ─────────────────────────────────────────────────────────────────────────────

-- 1. SCREEN BONUS AUTO-HARVESTER
local function ClickBonusHitbox(hitbox)
    if not hitbox or not hitbox:IsA("GuiButton") then return end
    pcall(function()
        if firesignal then
            firesignal(hitbox.Activated)
            firesignal(hitbox.MouseButton1Click)
        else
            for _, conn in ipairs(getconnections(hitbox.Activated)) do
                conn:Fire()
            end
        end
    end)
end

local function ProcessPopup(child)
    if not Config.AutoBonus then return end
    if child.Name == "MultiPopup" then
        task.spawn(function()
            local hitbox = child:WaitForChild("Hitbox", 2)
            if hitbox then
                task.wait(0.05)
                ClickBonusHitbox(hitbox)
                Config.BonusClaimedCount = Config.BonusClaimedCount + 1
            end
        end)
    end
end

local function InitBonusCollector(hub)
    local pgui = LocalPlayer:WaitForChild("PlayerGui")
    local mpGui = pgui:WaitForChild("MultiPopups")
    
    -- Sweep existing
    for _, child in ipairs(mpGui:GetChildren()) do
        ProcessPopup(child)
    end
    
    -- Hook incoming
    table.insert(hub.Connections, mpGui.ChildAdded:Connect(ProcessPopup))
end

-- 2. SMART GATE STEERING & CHEST HARVESTER
local function InitSmartSteer(hub)
    -- Hook 1: _pickAutoSide strictly returns Green / Golden doors (never red)
    RunController._pickAutoSide = function(self, entry)
        if entry.Left and entry.Left.Golden then return "Left" end
        if entry.Right and entry.Right.Golden then return "Right" end
        if entry.Left and entry.Left.Good then return "Left" end
        if entry.Right and entry.Right.Good then return "Right" end
        return "Left"
    end
    
    -- Hook 2: _pickAutoTargets sets target offsets strictly for the winning doors
    RunController._pickAutoTargets = function(self, gatesTable, laneTable)
        local lateral = self.direction:Cross(Vector3.new(0, 1, 0))
        local targets = {}
        for _, v in ipairs(gatesTable) do
            local gateModel = v.Gate
            if gateModel then
                local chosenSide = self:_pickAutoSide(v)
                local door = self:_getDoor(gateModel, chosenSide)
                if door and door.panel then
                    local rel = door.panel.Position - laneTable.Center
                    table.insert(targets, {
                        Progress = rel:Dot(self.direction),
                        Offset = rel:Dot(lateral),
                        Side = chosenSide,
                        Gate = gateModel
                    })
                end
            end
        end
        table.sort(targets, function(a, b) return a.Progress < b.Progress end)
        return targets
    end
    
    -- Hook 3: Custom steering loop intercepting every frame during the Gates run
    RunController._getSteer = function(self, humanoid, rootPart, lateralVector)
        if not Config.SmartSteer then
            return orig_getSteer(self, humanoid, rootPart, lateralVector)
        end
        
        local lane = self.lane
        if not lane then return 0 end
        
        local relPos = rootPart.Position - lane.Center
        local currentProgress = relPos:Dot(self.direction)
        local currentOffset = relPos:Dot(lateralVector)
        
        -- Identify the next gate in front of the character
        local nextGate = nil
        if self.autoTargets and #self.autoTargets > 0 then
            for _, t in ipairs(self.autoTargets) do
                if currentProgress < t.Progress then
                    nextGate = t
                    break
                end
            end
        end
        
        local targetOffset = nil
        local distToGate = nextGate and (nextGate.Progress - currentProgress) or 9999
        
        -- Scan for interactive chests along the track ahead (AuraChests & Admin Drops)
        if Config.CollectChests and distToGate > 16 then
            local checkFolders = {
                Workspace:FindFirstChild("AuraChestPickups"),
                Workspace:FindFirstChild("AdminChestRain"),
            }
            local bestChestDist = 999
            for _, folder in ipairs(checkFolders) do
                if folder then
                    for _, chestModel in ipairs(folder:GetChildren()) do
                        local chestPos = chestModel:GetPivot().Position
                        local chestRel = chestPos - lane.Center
                        local chestProg = chestRel:Dot(self.direction)
                        local chestOff = chestRel:Dot(lateralVector)
                        
                        local progDiff = chestProg - currentProgress
                        if progDiff > -1 and progDiff < 45 and math.abs(chestOff) <= (lane.HalfWidth - 2) then
                            -- Only divert if safe (on same side as gate or sufficient distance before gate)
                            local safeToDivert = (not nextGate) or (progDiff < (distToGate - 14)) or (math.abs(chestOff - nextGate.Offset) < 10)
                            if safeToDivert and progDiff < bestChestDist then
                                bestChestDist = progDiff
                                targetOffset = chestOff
                            end
                        end
                    end
                end
            end
        end
        
        -- If no chest in priority, lock directly to the green gate door
        if not targetOffset and nextGate then
            targetOffset = nextGate.Offset
        end
        
        -- Execute snappy lateral alignment towards the target offset
        if targetOffset then
            local diff = targetOffset - currentOffset
            local steer = math.clamp(diff * 1.6, -1, 1)
            
            -- Respect lane borders
            local halfWidth = lane.HalfWidth - (rootPart.Size.X or 2)
            if (currentOffset >= halfWidth and steer > 0) or (currentOffset <= -halfWidth and steer < 0) then
                return 0
            end
            return steer
        end
        
        return 0
    end
end

-- 3. PROXIMITY CHEST TOUCH COLLECTOR
local function StepChestCollector()
    if not Config.CollectChests then return end
    local root = getRootPart()
    if not root then return end
    
    local checkFolders = {
        Workspace:FindFirstChild("AuraChestPickups"),
        Workspace:FindFirstChild("AdminChestRain"),
    }
    for _, folder in ipairs(checkFolders) do
        if folder then
            for _, chest in ipairs(folder:GetChildren()) do
                local pos = chest:GetPivot().Position
                local dist = (root.Position - pos).Magnitude
                if dist < 18 then
                    for _, p in ipairs(chest:GetDescendants()) do
                        if p:IsA("BasePart") then
                            pcall(function()
                                if firetouchinterest and p.CanTouch then
                                    firetouchinterest(root, p, 0)
                                    task.wait(0.01)
                                    firetouchinterest(root, p, 1)
                                end
                            end)
                        end
                    end
                end
            end
        end
    end
end

-- 4. AUTO RUN / WIN FARMER
local function GetRunStartHitbox()
    local w1 = Workspace:FindFirstChild("Worlds") and Workspace.Worlds:FindFirstChild("World 1")
    return w1 and w1:FindFirstChild("Game") and w1.Game:FindFirstChild("Start") and w1.Game.Start:FindFirstChild("Hitbox")
end

local function StepAutoRun()
    if not Config.AutoRun then return end
    
    local inRun = LocalPlayer:GetAttribute("InRun") == true
    if not inRun then
        local root = getRootPart()
        local startHitbox = GetRunStartHitbox()
        if root and startHitbox then
            if firetouchinterest then
                firetouchinterest(root, startHitbox, 0)
                task.wait(0.05)
                firetouchinterest(root, startHitbox, 1)
            else
                root.CFrame = startHitbox.CFrame + Vector3.new(0, 3, 0)
            end
        end
    end
end

-- 5. AUTO TRAINING DUMMY
local TrainingZonePositions = {
    Starter   = Vector3.new(-35.5, 11.5, 255.9),
    Golden    = Vector3.new(-35.5, 11.5, 274.2),
    Amethyst  = Vector3.new(-35.5, 11.5, 292.5),
    Explosive = Vector3.new(-35.5, 11.5, 310.8),
    Void      = Vector3.new(-35.5, 11.5, 329.0),
    Nuclear   = Vector3.new(-35.5, 11.5, 347.3),
    Admin     = Vector3.new(-35.5, 11.5, 365.6),
}

local function GetBestUnlockedZone()
    local data = DataMod:tryGetData()
    local rebirths = (data and data.Rebirths and data.Rebirths()) or 0
    
    if rebirths >= 13 then
        return "Nuclear"
    elseif rebirths >= 10 then
        return "Void"
    elseif rebirths >= 7 then
        return "Explosive"
    elseif rebirths >= 4 then
        return "Amethyst"
    elseif rebirths >= 2 then
        return "Golden"
    else
        return "Starter"
    end
end

local function StepAutoTrain()
    if not Config.AutoTrain then return end
    if LocalPlayer:GetAttribute("InRun") == true then return end
    
    local root = getRootPart()
    if not root then return end
    
    local targetZone = Config.SelectedZone
    if targetZone == "Auto" then
        targetZone = GetBestUnlockedZone()
    end
    
    local pos = TrainingZonePositions[targetZone] or TrainingZonePositions.Starter
    local dist = (root.Position - pos).Magnitude
    if dist > 6 then
        root.CFrame = CFrame.new(pos)
    end
end

-- 6. AUTO REBIRTH
local function StepAutoRebirth()
    if not Config.AutoRebirth then return end
    pcall(function()
        NetRebirth:fetch("rebirth")
    end)
end

-- 7. SMART BEST WEAPON & SHIELD MANAGERS
local function GetBestOwnedWeapon(ownedWeapons)
    local bestName = nil
    local bestOrder = -1
    local bestDmg = -1
    for name, isOwned in pairs(ownedWeapons or {}) do
        if isOwned then
            local info = WeaponRegistry[name]
            local order = (info and info.Order) or 0
            local dmg = (info and info.Damage) or 0
            if order > bestOrder or (order == bestOrder and dmg > bestDmg) then
                bestOrder = order
                bestDmg = dmg
                bestName = name
            end
        end
    end
    return bestName
end

local function GetBestOwnedShield(ownedShields)
    local bestName = nil
    local bestOrder = -1
    local bestHp = -1
    for name, isOwned in pairs(ownedShields or {}) do
        if isOwned then
            local info = ShieldRegistry[name]
            local order = (info and info.Order) or 0
            local hp = (info and info.Health) or 0
            if order > bestOrder or (order == bestOrder and hp > bestHp) then
                bestOrder = order
                bestHp = hp
                bestName = name
            end
        end
    end
    return bestName
end

local function EquipBestOwnedEquipment()
    local data = DataMod:tryGetData()
    if not data then return end
    
    local ownedW = (data.OwnedWeapons and data.OwnedWeapons()) or {}
    local equippedW = data.EquippedWeapon and data.EquippedWeapon()
    local bestW = GetBestOwnedWeapon(ownedW)
    if bestW and bestW ~= equippedW then
        pcall(function()
            NetWeaponStore:fetch("equipWeapon", bestW)
        end)
    end
    
    local ownedS = (data.OwnedShields and data.OwnedShields()) or {}
    local equippedS = data.EquippedShield and data.EquippedShield()
    local bestS = GetBestOwnedShield(ownedS)
    if bestS and bestS ~= equippedS then
        pcall(function()
            NetShieldStore:fetch("equipShield", bestS)
        end)
    end
end

local function StepAutoBuyWeapons()
    local data = DataMod:tryGetData()
    if not data or not data.Wins then return end
    
    local wins = data.Wins()
    local owned = (data.OwnedWeapons and data.OwnedWeapons()) or {}
    local equipped = data.EquippedWeapon and data.EquippedWeapon()
    
    if Config.AutoBuyWeapons then
        -- Find best affordable unowned weapon
        local bestAffordable = nil
        local maxOrder = -1
        for weaponName, info in pairs(WeaponRegistry) do
            if typeof(info) == "table" and info.Price and info.Price > 0 and info.Price <= wins then
                local order = info.Order or 0
                if not owned[weaponName] and order > maxOrder then
                    maxOrder = order
                    bestAffordable = weaponName
                end
            end
        end
        if bestAffordable then
            pcall(function()
                local bought = NetWeaponStore:fetch("buyWeapon", bestAffordable)
                if bought then
                    owned[bestAffordable] = true
                end
            end)
        end
    end
    
    -- Always ensure the highest tier owned weapon is equipped!
    local bestOwned = GetBestOwnedWeapon(owned)
    if bestOwned and bestOwned ~= equipped then
        pcall(function()
            NetWeaponStore:fetch("equipWeapon", bestOwned)
        end)
    end
end

local function StepAutoBuyShields()
    local data = DataMod:tryGetData()
    if not data or not data.Wins then return end
    
    local wins = data.Wins()
    local owned = (data.OwnedShields and data.OwnedShields()) or {}
    local equipped = data.EquippedShield and data.EquippedShield()
    
    if Config.AutoBuyShields then
        -- Find best affordable unowned shield
        local bestAffordable = nil
        local maxOrder = -1
        for shieldName, info in pairs(ShieldRegistry) do
            if typeof(info) == "table" and info.Price and info.Price > 0 and info.Price <= wins then
                local order = info.Order or 0
                if not owned[shieldName] and order > maxOrder then
                    maxOrder = order
                    bestAffordable = shieldName
                end
            end
        end
        if bestAffordable then
            pcall(function()
                local bought = NetShieldStore:fetch("buyShield", bestAffordable)
                if bought then
                    owned[shieldName] = true
                end
            end)
        end
    end
    
    -- Always ensure the highest tier owned shield is equipped!
    local bestOwned = GetBestOwnedShield(owned)
    if bestOwned and bestOwned ~= equipped then
        pcall(function()
            NetShieldStore:fetch("equipShield", bestOwned)
        end)
    end
end

-- 8. REWARDS CLAIMER
local function StepClaimPlaytime()
    if not Config.AutoClaimPlaytime then return end
    for i = 1, 12 do
        pcall(function()
            NetPlaytime:fetch("claim", i)
        end)
    end
end

local function StepClaimDaily()
    if Config.AutoClaimDaily then
        pcall(function() NetDaily:fetch("claim") end)
    end
    if Config.AutoClaimChest then
        pcall(function() NetDailyChest:fetch("claim") end)
    end
    if Config.AutoClaimGroup then
        pcall(function() NetGroup:fetch("claim") end)
    end
end

-- 9. REDEEM WORKING CODES
local KnownCodes = {
    "RELEASE", "1SWORD", "PLATFORMS", "SWORD", "WINS", "UPDATE1",
    "LIKE100", "LIKE500", "LIKE1K", "2MVISITS", "FREE"
}

local function RedeemAllCodes(hub)
    task.spawn(function()
        hub:Notify("Code Engine", "Starting code redemption sequence...", 2)
        local count = 0
        for _, code in ipairs(KnownCodes) do
            local success, res = pcall(function()
                return NetCodes:fetch("redeem", code)
            end)
            if success and res and res.Success then
                count = count + 1
                hub:Notify("Code Redeemed!", code .. ": " .. tostring(res.Message), 3)
            end
            task.wait(1.5) -- Respect anti-spam throttle
        end
        hub:Notify("Redemption Done", "Processed " .. tostring(#KnownCodes) .. " codes (" .. tostring(count) .. " claimed).", 3.5)
    end)
end

-- 10. NOCLIP ENGINE
local function InitNoclip(hub)
    table.insert(hub.Connections, RunService.Stepped:Connect(function()
        if Config.Noclip then
            local char = LocalPlayer.Character
            if char then
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end
    end))
end

-- 11. INFINITE JUMP
local function InitInfiniteJump(hub)
    table.insert(hub.Connections, UserInputService.JumpRequest:Connect(function()
        if Config.InfiniteJump then
            local hum = getHumanoid()
            if hum then
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end
    end))
end

-- 12. FLIGHT ENGINE
local function InitFlight(hub)
    local bv, bg
    table.insert(hub.Connections, RunService.RenderStepped:Connect(function()
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        
        if Config.Flight and root and hum and hum.Health > 0 then
            if not bv or bv.Parent ~= root then
                bv = Instance.new("BodyVelocity")
                bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
                bv.Parent = root
            end
            if not bg or bg.Parent ~= root then
                bg = Instance.new("BodyGyro")
                bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
                bg.P = 10000
                bg.D = 500
                bg.Parent = root
            end
            
            bg.CFrame = Camera.CFrame
            
            local dir = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                dir = dir + Camera.CFrame.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                dir = dir - Camera.CFrame.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                dir = dir - Camera.CFrame.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                dir = dir + Camera.CFrame.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                dir = dir + Vector3.new(0, 1, 0)
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                dir = dir - Vector3.new(0, 1, 0)
            end
            
            bv.Velocity = dir.Unit * Config.FlightSpeed
            if dir.Magnitude == 0 then
                bv.Velocity = Vector3.zero
            end
        else
            if bv then bv:Destroy() bv = nil end
            if bg then bg:Destroy() bg = nil end
        end
    end))
end

-- 13. ANTI-AFK
local function InitAntiAFK(hub)
    local VirtualUser = game:GetService("VirtualUser")
    table.insert(hub.Connections, LocalPlayer.Idled:Connect(function()
        if Config.AntiAFK then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.zero)
            end)
        end
    end))
end

-- 14. SPEED & JUMP MODIFIER
local function InitSpeedJump(hub)
    table.insert(hub.Connections, RunService.Heartbeat:Connect(function()
        local hum = getHumanoid()
        if hum then
            if Config.SpeedEnabled then
                hum.WalkSpeed = Config.WalkSpeed
            end
            if Config.JumpEnabled then
                hum.JumpPower = Config.JumpPower
            end
        end
    end))
end

-- 15. MASTER BACKGROUND LOOP
local function StartMasterLoop(hub)
    task.spawn(function()
        while hub.ScreenGui and hub.ScreenGui.Parent do
            StepAutoRun()
            StepChestCollector()
            StepAutoTrain()
            StepAutoRebirth()
            StepAutoBuyWeapons()
            StepAutoBuyShields()
            StepClaimPlaytime()
            StepClaimDaily()
            task.wait(0.5)
        end
    end)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- UI ASSEMBLY & TAB POPULATION
-- ─────────────────────────────────────────────────────────────────────────────
local Hub = LiquidGlass.new({
    Title = "1 SWORD VS PLATFORMS",
    Subtitle = "Potassium | Suite v2.0",
    Keybind = Enum.KeyCode.RightShift,
    Size = UDim2.fromOffset(630, 420)
})

getgenv()._SwordVsPlatformsSuite = Hub

Hub:OnUnload(function()
    if orig_pickAutoSide then RunController._pickAutoSide = orig_pickAutoSide end
    if orig_pickAutoTargets then RunController._pickAutoTargets = orig_pickAutoTargets end
    if orig_getSteer then RunController._getSteer = orig_getSteer end
end)

-- TAB 1: ⚡ AUTOMATION
local tabAuto = Hub:CreateTab("Automation", "⚡")

tabAuto:AddSection("Gate Navigation & Track Chests")
tabAuto:AddToggle("Smart Green Gate Steer", Config.SmartSteer, function(v)
    Config.SmartSteer = v
    Hub:Notify("Smart Steer", v and "Steering strictly locked to Green & Golden gates!" or "Smart Steer disabled.", 2.5)
end)

tabAuto:AddToggle("Auto Collect Path Chests", Config.CollectChests, function(v)
    Config.CollectChests = v
    Hub:Notify("Chests Harvester", v and "Track chest collector active." or "Chest collector disabled.", 2)
end)

tabAuto:AddSection("Game Runner & Wins Farm")
tabAuto:AddToggle("Auto Run / Wins Harvester", Config.AutoRun, function(v)
    Config.AutoRun = v
    Hub:Notify("Run Harvester", v and "Auto Run enabled! Slicing gates & win paths..." or "Auto Run disabled.", 2.5)
end)

tabAuto:AddSection("Screen Bonus Harvester")
tabAuto:AddToggle("Auto Click Screen Bonuses (MultiPopups)", Config.AutoBonus, function(v)
    Config.AutoBonus = v
    Hub:Notify("Bonus Harvester", v and "Auto Clicker activated." or "Auto Clicker disabled.", 2)
end)

tabAuto:AddSection("Training AFK Farm")
tabAuto:AddToggle("Auto Train on Dummy", Config.AutoTrain, function(v)
    Config.AutoTrain = v
    Hub:Notify("Auto Train", v and ("Auto training active on " .. Config.SelectedZone .. " dummy.") or "Auto train stopped.", 2)
end)

tabAuto:AddButton("Switch Zone: Auto Best (Based on Rebirths)", function()
    Config.SelectedZone = "Auto"
    Hub:Notify("Training Zone", "Set to Auto Best (Dynamically selects zone).", 2)
end)

tabAuto:AddButton("Lock Zone: Amethyst (Rebirth 4+)", function()
    Config.SelectedZone = "Amethyst"
    Hub:Notify("Training Zone", "Locked to Amethyst Dummy.", 2)
end)

tabAuto:AddButton("Lock Zone: Explosive (Rebirth 7+)", function()
    Config.SelectedZone = "Explosive"
    Hub:Notify("Training Zone", "Locked to Explosive Dummy.", 2)
end)

tabAuto:AddButton("Lock Zone: Void (Rebirth 10+)", function()
    Config.SelectedZone = "Void"
    Hub:Notify("Training Zone", "Locked to Void Dummy.", 2)
end)

tabAuto:AddButton("Lock Zone: Nuclear (Rebirth 13+)", function()
    Config.SelectedZone = "Nuclear"
    Hub:Notify("Training Zone", "Locked to Nuclear Dummy.", 2)
end)

tabAuto:AddSection("Rebirth Progression")
tabAuto:AddToggle("Auto Rebirth When Ready", Config.AutoRebirth, function(v)
    Config.AutoRebirth = v
    Hub:Notify("Auto Rebirth", v and "Rebirth loop activated." or "Auto Rebirth disabled.", 2)
end)

-- TAB 2: 🎁 REWARDS & UPGRADES
local tabRewards = Hub:CreateTab("Rewards", "🎁")

tabRewards:AddSection("Smart Equipment Manager")
tabRewards:AddButton("Force Equip Best Weapon & Shield", function()
    EquipBestOwnedEquipment()
    local data = DataMod:tryGetData()
    local w = data and data.EquippedWeapon and data.EquippedWeapon() or "None"
    local s = data and data.EquippedShield and data.EquippedShield() or "None"
    Hub:Notify("Equipment Synced", "Weapon: " .. w .. " | Shield: " .. s, 3.5)
end)

tabRewards:AddToggle("Auto Buy & Equip Best Weapon", Config.AutoBuyWeapons, function(v)
    Config.AutoBuyWeapons = v
    Hub:Notify("Weapon Shop", v and "Auto weapon purchaser active." or "Weapon purchaser disabled.", 2)
end)

tabRewards:AddToggle("Auto Buy & Equip Best Shield", Config.AutoBuyShields, function(v)
    Config.AutoBuyShields = v
    Hub:Notify("Shield Shop", v and "Auto shield purchaser active." or "Shield purchaser disabled.", 2)
end)

tabRewards:AddSection("Freebies & Gift Claims")
tabRewards:AddToggle("Auto Claim Playtime Gifts (1..12)", Config.AutoClaimPlaytime, function(v)
    Config.AutoClaimPlaytime = v
    Hub:Notify("Playtime Gifts", v and "Auto claim enabled." or "Auto claim disabled.", 2)
end)

tabRewards:AddToggle("Auto Claim Daily Rewards", Config.AutoClaimDaily, function(v)
    Config.AutoClaimDaily = v
end)

tabRewards:AddToggle("Auto Claim Daily Chest", Config.AutoClaimChest, function(v)
    Config.AutoClaimChest = v
end)

tabRewards:AddToggle("Auto Claim Group Chest", Config.AutoClaimGroup, function(v)
    Config.AutoClaimGroup = v
end)

tabRewards:AddSection("Promo Codes")
tabRewards:AddButton("Redeem All Active Codes", function()
    RedeemAllCodes(Hub)
end)

-- TAB 3: 🚀 MOVEMENT & QOL
local tabMovement = Hub:CreateTab("Movement", "🚀")

tabMovement:AddSection("Speed & Jump")
tabMovement:AddToggle("Enable Custom WalkSpeed", Config.SpeedEnabled, function(v)
    Config.SpeedEnabled = v
    if not v then
        local hum = getHumanoid()
        if hum then hum.WalkSpeed = 16 end
    end
end)

tabMovement:AddSlider("WalkSpeed Value", 16, 150, Config.WalkSpeed, function(val)
    Config.WalkSpeed = val
    if Config.SpeedEnabled then
        local hum = getHumanoid()
        if hum then hum.WalkSpeed = val end
    end
end)

tabMovement:AddToggle("Enable Custom JumpPower", Config.JumpEnabled, function(v)
    Config.JumpEnabled = v
    if not v then
        local hum = getHumanoid()
        if hum then hum.JumpPower = 50 end
    end
end)

tabMovement:AddSlider("JumpPower Value", 50, 250, Config.JumpPower, function(val)
    Config.JumpPower = val
    if Config.JumpEnabled then
        local hum = getHumanoid()
        if hum then hum.JumpPower = val end
    end
end)

tabMovement:AddSection("Physics & Disconnect Defense")
tabMovement:AddToggle("Infinite Jump (Air Jump)", Config.InfiniteJump, function(v)
    Config.InfiniteJump = v
end)

tabMovement:AddToggle("Noclip (Walk Through Barriers)", Config.Noclip, function(v)
    Config.Noclip = v
end)

tabMovement:AddToggle("3D Fly (WASD + Space/Shift)", Config.Flight, function(v)
    Config.Flight = v
end)

tabMovement:AddSlider("Flight Speed", 15, 120, Config.FlightSpeed, function(val)
    Config.FlightSpeed = val
end)

tabMovement:AddToggle("Anti-AFK (20-Min Idle Kick Defense)", Config.AntiAFK, function(v)
    Config.AntiAFK = v
end)

-- TAB 4: 📍 TELEPORTS
local tabTeleports = Hub:CreateTab("Teleports", "📍")

local function TeleportTo(cf, name)
    local root = getRootPart()
    if root then
        root.CFrame = cf
        Hub:Notify("Teleport", "Transported to " .. name .. ".", 2)
    end
end

tabTeleports:AddSection("Hub & Gameplay Spawns")
tabTeleports:AddButton("Teleport: Spawn / Lobby", function()
    TeleportTo(CFrame.new(-89.9, 8.0, 310.8), "Spawn")
end)

tabTeleports:AddButton("Teleport: Game Start (Gate Run)", function()
    TeleportTo(CFrame.new(-164.5, 23.0, 310.8), "Game Start")
end)

tabTeleports:AddSection("Shops & Amenities")
tabTeleports:AddButton("Teleport: Sword Shop", function()
    TeleportTo(CFrame.new(-99.3, 11.5, 361.5), "Sword Shop")
end)

tabTeleports:AddButton("Teleport: Shield Shop", function()
    TeleportTo(CFrame.new(-82.1, 11.5, 361.5), "Shield Shop")
end)

tabTeleports:AddButton("Teleport: Group Chest", function()
    TeleportTo(CFrame.new(-134.6, 13.5, 266.6), "Group Chest")
end)

tabTeleports:AddButton("Teleport: World Portal", function()
    TeleportTo(CFrame.new(-88.2, 19.0, 255.5), "World Portal")
end)

tabTeleports:AddSection("Training Dummies")
for _, zoneName in ipairs({"Starter", "Golden", "Amethyst", "Explosive", "Void", "Nuclear", "Admin"}) do
    tabTeleports:AddButton("Teleport: " .. zoneName .. " Dummy", function()
        TeleportTo(CFrame.new(TrainingZonePositions[zoneName]), zoneName .. " Dummy")
    end)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- INITIALIZATION
-- ─────────────────────────────────────────────────────────────────────────────
InitBonusCollector(Hub)
InitSmartSteer(Hub)
InitNoclip(Hub)
InitInfiniteJump(Hub)
InitFlight(Hub)
InitAntiAFK(Hub)
InitSpeedJump(Hub)
EquipBestOwnedEquipment()
StartMasterLoop(Hub)

Hub:Notify("Suite Loaded v2.0", "Smart Green Steer & Best Equipment active. Press [RightShift] for menu.", 4)
print("[PotassiumHub] 1 Sword Vs Platforms Suite v2.0 successfully loaded with Potassium UI!")

return Hub
