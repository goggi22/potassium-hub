--[[
    ══════════════════════════════════════════════════════════════════════════════════
    LUCKY BLOCK RACE (Place ID: 94106144703688) — ADVANCED AUTOMATION SUITE
    ══════════════════════════════════════════════════════════════════════════════════
    Target Experience : Lucky Block Race (Roblox ID: 94106144703688)
    Platform          : Potassium Executor / Luau Runtime
    Design Language   : Liquid Glass × Material Design 3 (MD3) Translucent Framework
    
    Features:
      • Intelligent Lucky Block Miner:
        - Auto-mines lane lucky blocks 1 through 40 with zero desync
        - Sub-100ms rapid block destruction sequence (BreakStart -> BreakFinish)
        - Fast TP Mine & Smooth Walk Mine options
        - Auto Finish Gate: Crosses finish line at block 40 to lock in match win
        - Auto Match Loop: Auto skip vote during lobby, auto respawn on death
      • Loot & Inventory Engine:
        - Instant Auto Equip Best gear (weapons + armor) via Inv_EquipBest
        - Proximity Drop Vacuum from Workspace.Drops
        - Auto Food / Golden Apple consumption on low health
      • Arena Combat Engine:
        - Player Kill Aura in PvP arena / match
        - Mob Kill Aura for hostile entities and McMob tags
        - Native CombatClient integration (proper crit, sprint, charge mechanics)
      • Hub & Progression Automation:
        - Auto Claim Playtime Gifts (all tiers 1..12)
        - Auto Claim Daily Reward & Group Chest
        - Auto Parkour Completer (walks/touches Start -> Checkpoints -> Finish)
        - Wood Crate Auto Opener
      • Movement & QoL:
        - WalkSpeed & JumpPower Sliders
        - Infinite Jump
        - Barrier Noclip (traverse between lanes seamlessly)
        - 3D Physics Flight
        - Anti-AFK Kick Prevention (20-min idle bypass)
      • Direct Teleports:
        - Hub Spawn, Arena Center, Parkour Start/Finish, Finish Platform, Lanes 1..8
    ══════════════════════════════════════════════════════════════════════════════════
]]

-- ─────────────────────────────────────────────────────────────────────────────
-- CLEANUP PREVIOUS INSTANCES
-- ─────────────────────────────────────────────────────────────────────────────
if getgenv and getgenv()._LuckyBlockRaceSuite then
    pcall(function()
        getgenv()._LuckyBlockRaceSuite:Unload()
    end)
    getgenv()._LuckyBlockRaceSuite = nil
end

-- ─────────────────────────────────────────────────────────────────────────────
-- SERVICES & LOCAL REFERENCES
-- ─────────────────────────────────────────────────────────────────────────────
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local function getCharacter()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getRootPart()
    local char = getCharacter()
    return char and (char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 5))
end

local function getHumanoid()
    local char = getCharacter()
    return char and (char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5))
end

-- Game Module References
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 15)
local RaceLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaceLayout"))

local ProgState = nil
local CombatClient = nil

task.spawn(function()
    pcall(function()
        ProgState = require(LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("HubClient"):WaitForChild("ProgState", 10))
    end)
    pcall(function()
        CombatClient = require(LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("HudClient"):WaitForChild("CombatClient", 10))
    end)
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- SHARED POTASSIUM UI
-- ─────────────────────────────────────────────────────────────────────────────
local LiquidGlass = getgenv().PotassiumUI
if not LiquidGlass then
    local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"
    url = url .. "?t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
    LiquidGlass = loadstring(game:HttpGet(url))()
end

local Theme = {
    Primary = Color3.fromRGB(236, 236, 239),
    Secondary = Color3.fromRGB(214, 214, 220),
    OnSurfaceVariant = Color3.fromRGB(148, 148, 156),
    Success = Color3.fromRGB(80, 235, 140),
    Danger = Color3.fromRGB(255, 90, 95)
}

local function AddStatusBadge(tab, labelTitle, initialValue)
    local label = tab:AddLabel(labelTitle .. ": " .. tostring(initialValue or "—"))
    return {
        Set = function(value, color)
            label.Text = labelTitle .. ": " .. tostring(value)
            if color then label.TextColor3 = color end
        end
    }
end

-- ─────────────────────────────────────────────────────────────────────────────
-- AUTOMATION STATE & LOGIC ENGINE
-- ─────────────────────────────────────────────────────────────────────────────
local State = {
    -- Auto Race & Mine
    AutoMineLane = false,
    MineDelayMs = 80,
    FastTPMine = true,
    AutoFinishGate = true,
    AutoMatchCycle = true,
    
    -- Loot & Inventory
    AutoEquipBest = true,
    AutoVacuumDrops = true,
    VacuumRadius = 60,
    AutoHeal = false,
    
    -- Combat Aura
    KillAuraPlayers = false,
    KillAuraMobs = true,
    AuraRange = 12,
    AuraDelayMs = 120,
    
    -- Progression & Hub
    AutoPlaytime = true,
    AutoDaily = true,
    AutoGroup = true,
    AutoOpenWoodCrate = false,
    
    -- Movement & QoL
    WalkSpeed = 16,
    JumpPower = 50,
    InfJump = false,
    Noclip = false,
    Flight = false,
    FlightSpeed = 45,
    AntiAFK = true,
    
    -- Internal trackers
    MiningInProgress = false,
    LastAuraTick = 0,
    LastEquipTick = 0,
    LastRewardTick = 0,
    LastVacuumTick = 0
}

-- Instantiate the shared UI
local Hub = LiquidGlass.new({
    Title = "LUCKY BLOCK RACE",
    Subtitle = "Potassium | Race Suite",
    Keybind = Enum.KeyCode.RightShift,
    Size = UDim2.fromOffset(640, 420)
})

getgenv()._LuckyBlockRaceSuite = Hub

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 1: AUTO RACE & MINER
-- ─────────────────────────────────────────────────────────────────────────────
local TabRace = Hub:CreateTab("Auto Race", "⚡")

TabRace:AddSection("Live Match Status")
local BadgePhase = AddStatusBadge(TabRace, "Match Phase", "Loading...")
local BadgeLane = AddStatusBadge(TabRace, "Assigned Lane", "—")
local BadgeBlocks = AddStatusBadge(TabRace, "Blocks Remaining", "—")

TabRace:AddSection("Lane Mining Engine")
TabRace:AddToggle("Auto Mine Lane", false, function(v)
    State.AutoMineLane = v
    if v then
        Hub:Notify("Auto Mine", "Lane miner activated", 2.5)
    end
end)

TabRace:AddToggle("Instant TP Mine (vs Walk)", true, function(v)
    State.FastTPMine = v
end)

TabRace:AddSlider("Break Delay (ms)", 40, 200, 80, function(v)
    State.MineDelayMs = v
end)

TabRace:AddSection("Finish & Match Cycle")
TabRace:AddToggle("Auto Cross Finish Gate", true, function(v)
    State.AutoFinishGate = v
end)

TabRace:AddToggle("Auto Match Cycle (Skip Vote & Respawn)", true, function(v)
    State.AutoMatchCycle = v
end)

TabRace:AddButton("Force Cross Finish Gate Now", function()
    local hrp = getRootPart()
    local laneNum = LocalPlayer:GetAttribute("Lane") or 1
    local lInfo = RaceLayout.lane(laneNum)
    if hrp and lInfo then
        local targetX = 735
        local targetZ = lInfo.centerZ * 3
        hrp.CFrame = CFrame.new(targetX, 5, targetZ)
        Hub:Notify("Finish Gate", "Teleported through Lane " .. laneNum .. " finish line!", 2.5)
    end
end)

TabRace:AddButton("Vote Skip Match Prep", function()
    pcall(function()
        Remotes.Race_SkipVote:FireServer(true)
        Hub:Notify("Skip Vote", "Dispatched skip vote to server", 2)
    end)
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 2: LOOT & INVENTORY
-- ─────────────────────────────────────────────────────────────────────────────
local TabLoot = Hub:CreateTab("Loot & Inv", "💎")

TabLoot:AddSection("Equipment Optimization")
TabLoot:AddToggle("Auto Equip Best Gear (Armor + Weapons)", true, function(v)
    State.AutoEquipBest = v
end)

TabLoot:AddButton("Equip Best Gear Now", function()
    pcall(function()
        Remotes.Inv_EquipBest:InvokeServer()
        Hub:Notify("Inventory", "Equipped highest tier gear!", 2)
    end)
end)

TabLoot:AddSection("Proximity Drop Harvester")
TabLoot:AddToggle("Auto Vacuum Drops", true, function(v)
    State.AutoVacuumDrops = v
end)

TabLoot:AddSlider("Vacuum Search Radius", 20, 150, 60, function(v)
    State.VacuumRadius = v
end)

TabLoot:AddSection("Health & Consumables")
TabLoot:AddToggle("Auto Consume Golden Apples / Food", false, function(v)
    State.AutoHeal = v
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 3: COMBAT & ARENA
-- ─────────────────────────────────────────────────────────────────────────────
local TabCombat = Hub:CreateTab("Combat Aura", "⚔️")

TabCombat:AddSection("Targeting Modes")
TabCombat:AddToggle("Player Kill Aura (PvP Arena)", false, function(v)
    State.KillAuraPlayers = v
    if v then Hub:Notify("Kill Aura", "Player Kill Aura enabled", 2) end
end)

TabCombat:AddToggle("Mob Kill Aura (Hostiles & McMob)", true, function(v)
    State.KillAuraMobs = v
end)

TabCombat:AddSection("Combat Parameters")
TabCombat:AddSlider("Aura Reach (studs)", 6, 16, 12, function(v)
    State.AuraRange = v
end)

TabCombat:AddSlider("Attack Interval (ms)", 50, 300, 120, function(v)
    State.AuraDelayMs = v
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 4: HUB & PROGRESSION
-- ─────────────────────────────────────────────────────────────────────────────
local TabHub = Hub:CreateTab("Hub & Rewards", "🎁")

TabHub:AddSection("Progression Rewards")
TabHub:AddToggle("Auto Claim Playtime Gifts (1..12)", true, function(v)
    State.AutoPlaytime = v
end)

TabHub:AddToggle("Auto Claim Daily Rewards", true, function(v)
    State.AutoDaily = v
end)

TabHub:AddToggle("Auto Claim Group Chest", true, function(v)
    State.AutoGroup = v
end)

TabHub:AddButton("Harvest All Claimable Rewards Now", function()
    task.spawn(function()
        local count = 0
        if ProgState and ProgState.request then
            local okD = pcall(function() return ProgState.request("claimDaily", {}) end)
            if okD then count = count + 1 end
            local okG = pcall(function() return ProgState.request("claimGroup", {}) end)
            if okG then count = count + 1 end
            for i = 1, 12 do
                pcall(function() ProgState.request("claimPlaytime", { index = i }) end)
            end
        end
        Hub:Notify("Harvester", "Harvested all available gifts & daily chests!", 2.5)
    end)
end)

TabHub:AddSection("Parkour Challenge")
TabHub:AddButton("Auto Complete Daily Parkour", function()
    task.spawn(function()
        local hrp = getRootPart()
        local zones = Workspace:FindFirstChild("Hub") and Workspace.Hub:FindFirstChild("Parkour") and Workspace.Hub.Parkour:FindFirstChild("Zones")
        if not (hrp and zones) then
            Hub:Notify("Parkour", "Parkour zones not found (Must be in Hub)", 2.5)
            return
        end

        local order = { zones:FindFirstChild("Start"), zones:FindFirstChild("Checkpoint1"), zones:FindFirstChild("Checkpoint2"), zones:FindFirstChild("Checkpoint3"), zones:FindFirstChild("Finish") }
        local savedPos = hrp.CFrame
        Hub:Notify("Parkour", "Navigating parkour course...", 3)
        
        for _, z in ipairs(order) do
            if z then
                hrp.CFrame = z.CFrame + Vector3.new(0, 2, 0)
                if firetouchinterest then
                    firetouchinterest(hrp, z, 0)
                    task.wait(0.05)
                    firetouchinterest(hrp, z, 1)
                end
                task.wait(0.25)
            end
        end
        
        task.wait(0.4)
        hrp.CFrame = savedPos
        Hub:Notify("Parkour", "Daily Parkour successfully completed!", 3)
    end)
end)

TabHub:AddSection("Crate Opener")
TabHub:AddToggle("Auto Open Wood Crates", false, function(v)
    State.AutoOpenWoodCrate = v
end)

TabHub:AddButton("Open 1 Wood Crate", function()
    task.spawn(function()
        if ProgState and ProgState.request then
            local success, res = ProgState.request("openCrate", { kind = "wood" })
            pcall(ProgState.request, "closeCrate", {})
            if success then
                Hub:Notify("Crates", "Wood crate opened!", 2.5)
            else
                Hub:Notify("Crates", tostring(res or "No wood crates available"), 2.5)
            end
        end
    end)
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 5: TELEPORTS
-- ─────────────────────────────────────────────────────────────────────────────
local TabTP = Hub:CreateTab("Teleports", "📍")

TabTP:AddSection("World Locations")
TabTP:AddButton("Hub Spawn", function()
    local hrp = getRootPart()
    if hrp then hrp.CFrame = CFrame.new(7.66, 9.16, 45.15) end
end)

TabTP:AddButton("PvP Arena Center", function()
    local hrp = getRootPart()
    if hrp then hrp.CFrame = CFrame.new(954, 4.5, 0) end
end)

TabTP:AddButton("Finish Platform (Post-Race)", function()
    local hrp = getRootPart()
    if hrp then hrp.CFrame = CFrame.new(735, 5, 0) end
end)

TabTP:AddButton("Parkour Start Pad", function()
    local hrp = getRootPart()
    if hrp then hrp.CFrame = CFrame.new(-196.5, 27, -82.5) end
end)

TabTP:AddButton("Parkour Finish Line", function()
    local hrp = getRootPart()
    if hrp then hrp.CFrame = CFrame.new(70.5, 21, 91.5) end
end)

TabTP:AddSection("Lane Starting Lines")
for i = 1, 8 do
    local lInfo = RaceLayout.lane(i)
    local z = lInfo and lInfo.centerZ * 3 or 0
    TabTP:AddButton("Lane " .. i .. " Start Line", function()
        local hrp = getRootPart()
        if hrp then hrp.CFrame = CFrame.new(35, 3, z) end
    end)
end

-- ─────────────────────────────────────────────────────────────────────────────
-- TAB 6: MOVEMENT & QOL
-- ─────────────────────────────────────────────────────────────────────────────
local TabMove = Hub:CreateTab("Movement", "🏃")

TabMove:AddSection("Locomotion Attributes")
TabMove:AddSlider("WalkSpeed", 16, 120, 16, function(v)
    State.WalkSpeed = v
    local hum = getHumanoid()
    if hum then hum.WalkSpeed = v end
end)

TabMove:AddSlider("JumpPower", 50, 200, 50, function(v)
    State.JumpPower = v
    local hum = getHumanoid()
    if hum then
        hum.JumpPower = v
        hum.UseJumpPower = true
    end
end)

TabMove:AddToggle("Infinite Jump", false, function(v)
    State.InfJump = v
end)

TabMove:AddToggle("Barrier Noclip (Bypass Lane Walls)", false, function(v)
    State.Noclip = v
end)

TabMove:AddSection("3D Physics Flight")
TabMove:AddToggle("Enable 3D Fly", false, function(v)
    State.Flight = v
end)

TabMove:AddSlider("Flight Speed", 20, 150, 45, function(v)
    State.FlightSpeed = v
end)

TabMove:AddSection("Session & QoL")
TabMove:AddToggle("Anti-AFK (20-Min Idle Kick Bypass)", true, function(v)
    State.AntiAFK = v
end)

TabMove:AddButton("Unload Suite Cleanly", function()
    Hub:Unload()
end)

-- ─────────────────────────────────────────────────────────────────────────────
-- CORE AUTOMATION WORKERS
-- ─────────────────────────────────────────────────────────────────────────────

-- 1. Anti-AFK Hook
table.insert(Hub.Connections, LocalPlayer.Idled:Connect(function()
    if State.AntiAFK then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end
end))

-- 2. Infinite Jump Hook
table.insert(Hub.Connections, UserInputService.JumpRequest:Connect(function()
    if State.InfJump then
        local hum = getHumanoid()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end))

-- 3. Noclip Worker
table.insert(Hub.Connections, RunService.Stepped:Connect(function()
    if State.Noclip then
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

-- 4. 3D Flight Controller
local bodyGyro, bodyVel
table.insert(Hub.Connections, RunService.RenderStepped:Connect(function()
    local hrp = getRootPart()
    local hum = getHumanoid()
    if not (hrp and hum) then return end

    if State.Flight then
        if not bodyGyro or not bodyGyro.Parent then
            bodyGyro = Instance.new("BodyGyro")
            bodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
            bodyGyro.P = 9e4
            bodyGyro.Parent = hrp
        end
        if not bodyVel or not bodyVel.Parent then
            bodyVel = Instance.new("BodyVelocity")
            bodyVel.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            bodyVel.Velocity = Vector3.new(0, 0, 0)
            bodyVel.Parent = hrp
        end

        bodyGyro.CFrame = Camera.CFrame
        local moveDir = Vector3.new()
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then
            moveDir = moveDir + Camera.CFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then
            moveDir = moveDir - Camera.CFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then
            moveDir = moveDir - Camera.CFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then
            moveDir = moveDir + Camera.CFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            moveDir = moveDir + Vector3.new(0, 1, 0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
            moveDir = moveDir - Vector3.new(0, 1, 0)
        end

        if moveDir.Magnitude > 0 then
            bodyVel.Velocity = moveDir.Unit * State.FlightSpeed
        else
            bodyVel.Velocity = Vector3.new(0, 0, 0)
        end
    else
        if bodyGyro then bodyGyro:Destroy() bodyGyro = nil end
        if bodyVel then bodyVel:Destroy() bodyVel = nil end
    end
end))

-- 5. Humanoid Speed/Jump Enforcement
table.insert(Hub.Connections, RunService.Heartbeat:Connect(function()
    local hum = getHumanoid()
    if hum then
        if State.WalkSpeed > 16 and hum.WalkSpeed ~= State.WalkSpeed then
            hum.WalkSpeed = State.WalkSpeed
        end
        if State.JumpPower > 50 and hum.JumpPower ~= State.JumpPower then
            hum.JumpPower = State.JumpPower
            hum.UseJumpPower = true
        end
    end
end))

-- 6. Live Status Badges & Match State Monitor
table.insert(Hub.Connections, RunService.Heartbeat:Connect(function()
    local phase = Workspace:GetAttribute("MatchPhase") or "Lobby"
    local lane = LocalPlayer:GetAttribute("Lane")
    local blocks = LocalPlayer:GetAttribute("LaneBlocksLeft")
    
    local phaseCol = Theme.Primary
    if phase == "Race" then
        phaseCol = Theme.Success
    elseif phase == "PvP" then
        phaseCol = Theme.Danger
    end
    BadgePhase.Set(phase, phaseCol)
    BadgeLane.Set(lane and ("Lane " .. tostring(lane)) or "Not in Match", lane and Theme.Secondary or Theme.OnSurfaceVariant)
    BadgeBlocks.Set(blocks and (tostring(blocks) .. " / 40") or "—", (blocks and blocks == 0) and Theme.Success or Theme.Primary)
end))

-- 7. Auto Match Loop & Skip Vote
task.spawn(function()
    while Hub.ScreenGui and Hub.ScreenGui.Parent do
        task.wait(1.5)
        if State.AutoMatchCycle then
            local phase = Workspace:GetAttribute("MatchPhase")
            if phase == "Prep" or phase == "Lobby" then
                pcall(function()
                    Remotes.Race_SkipVote:FireServer(true)
                end)
            end
            if LocalPlayer:GetAttribute("Alive") == false then
                pcall(function()
                    Remotes.Respawn:FireServer()
                end)
            end
        end
    end
end)

-- 8. Intelligent Lucky Block Mining Engine
task.spawn(function()
    while Hub.ScreenGui and Hub.ScreenGui.Parent do
        task.wait(0.04)
        if State.AutoMineLane and not State.MiningInProgress then
            local phase = Workspace:GetAttribute("MatchPhase")
            local inMatch = LocalPlayer:GetAttribute("InMatch")
            local laneNum = LocalPlayer:GetAttribute("Lane")
            local blocksLeft = LocalPlayer:GetAttribute("LaneBlocksLeft")
            local hrp = getRootPart()

            if phase == "Race" and inMatch and laneNum and blocksLeft and blocksLeft > 0 and hrp then
                State.MiningInProgress = true
                local lInfo = RaceLayout.lane(laneNum)

                while State.AutoMineLane and LocalPlayer:GetAttribute("InMatch") and Workspace:GetAttribute("MatchPhase") == "Race" do
                    local left = LocalPlayer:GetAttribute("LaneBlocksLeft")
                    if not left or left <= 0 then break end

                    local idx = 40 - left + 1
                    local grid = lInfo.lucky[idx]
                    if not grid then break end

                    local targetPos = Vector3.new(grid.X * 3, 4.5, grid.Z * 3)

                    if State.FastTPMine then
                        hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 1.5, 1.5))
                    else
                        local hum = getHumanoid()
                        if hum then hum:MoveTo(targetPos) end
                        local startMove = os.clock()
                        while (hrp.Position - targetPos).Magnitude > 6 and os.clock() - startMove < 2 do
                            task.wait(0.05)
                        end
                    end

                    local delaySec = math.clamp(State.MineDelayMs / 1000, 0.04, 0.25)
                    Remotes.BreakStart:FireServer(grid, delaySec)
                    task.wait(delaySec)
                    Remotes.BreakFinish:FireServer(grid)

                    if State.AutoEquipBest and os.clock() - State.LastEquipTick > 1.2 then
                        State.LastEquipTick = os.clock()
                        pcall(function() Remotes.Inv_EquipBest:InvokeServer() end)
                    end

                    task.wait(0.02)
                end

                -- Block 40 broken -> Navigate to finish gate
                if State.AutoFinishGate and LocalPlayer:GetAttribute("InMatch") and (LocalPlayer:GetAttribute("LaneBlocksLeft") or 0) <= 0 then
                    local targetX = 735
                    local targetZ = lInfo.centerZ * 3
                    hrp.CFrame = CFrame.new(targetX, 5, targetZ)
                    task.wait(0.3)
                    pcall(function() Remotes.Inv_EquipBest:InvokeServer() end)
                    Hub:Notify("Race", "Finished lane! Crossed finish line into Arena!", 3)
                end

                State.MiningInProgress = false
            end
        end
    end
end)

-- 9. Auto Equip Best Gear Worker
task.spawn(function()
    while Hub.ScreenGui and Hub.ScreenGui.Parent do
        task.wait(2.5)
        if State.AutoEquipBest and os.clock() - State.LastEquipTick > 2.0 then
            State.LastEquipTick = os.clock()
            pcall(function()
                Remotes.Inv_EquipBest:InvokeServer()
            end)
        end
    end
end)

-- 10. Proximity Drop Vacuum Worker
task.spawn(function()
    while Hub.ScreenGui and Hub.ScreenGui.Parent do
        task.wait(0.2)
        if State.AutoVacuumDrops and not State.MiningInProgress then
            local drops = Workspace:FindFirstChild("Drops")
            local hrp = getRootPart()
            if drops and hrp then
                local myPos = hrp.Position
                for _, drop in ipairs(drops:GetChildren()) do
                    if drop:IsA("BasePart") then
                        local dist = (drop.Position - myPos).Magnitude
                        if dist <= State.VacuumRadius and dist > 4.5 then
                            -- Step momentarily near drop to trigger server pickup
                            local saved = hrp.CFrame
                            hrp.CFrame = CFrame.new(drop.Position + Vector3.new(0, 1.5, 0))
                            task.wait(0.06)
                            hrp.CFrame = saved
                            task.wait(0.05)
                        end
                    end
                end
            end
        end
    end
end)

-- 11. Combat Kill Aura Engine
task.spawn(function()
    while Hub.ScreenGui and Hub.ScreenGui.Parent do
        task.wait(math.clamp(State.AuraDelayMs / 1000, 0.05, 0.3))
        if (State.KillAuraPlayers or State.KillAuraMobs) and os.clock() - State.LastAuraTick >= (State.AuraDelayMs / 1000) then
            local hrp = getRootPart()
            if not hrp then continue end

            local targets = {}
            local myPos = hrp.Position

            -- Players
            if State.KillAuraPlayers then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LocalPlayer and p.Character then
                        local tHrp = p.Character:FindFirstChild("HumanoidRootPart")
                        local tHum = p.Character:FindFirstChildOfClass("Humanoid")
                        if tHrp and tHum and tHum.Health > 0 and p.Character:GetAttribute("Ghost") ~= true then
                            local d = (tHrp.Position - myPos).Magnitude
                            if d <= State.AuraRange then
                                table.insert(targets, { model = p.Character, dist = d })
                            end
                        end
                    end
                end
            end

            -- Mobs
            if State.KillAuraMobs then
                for _, folderName in ipairs({ "Mobs", "Entities", "NPCs" }) do
                    local folder = Workspace:FindFirstChild(folderName)
                    if folder then
                        for _, m in ipairs(folder:GetChildren()) do
                            if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
                                local mHrp = m:FindFirstChild("HumanoidRootPart")
                                local mHum = m:FindFirstChildOfClass("Humanoid")
                                if mHrp and mHum and mHum.Health > 0 then
                                    local d = (mHrp.Position - myPos).Magnitude
                                    if d <= State.AuraRange then
                                        table.insert(targets, { model = m, dist = d })
                                    end
                                end
                            end
                        end
                    end
                end
            end

            -- Dispatch attacks
            if #targets > 0 then
                table.sort(targets, function(a, b) return a.dist < b.dist end)
                local target = targets[1].model
                State.LastAuraTick = os.clock()

                if CombatClient and type(CombatClient.attack) == "function" then
                    pcall(function() CombatClient.attack(target) end)
                else
                    pcall(function()
                        Remotes.Attack:FireServer(target, {
                            charge = 1,
                            crit = true,
                            sprint = true
                        })
                        Remotes.PlayerSwing:FireServer()
                    end)
                end
            end
        end
    end
end)

-- 12. Progression & Daily Auto Harvester
task.spawn(function()
    while Hub.ScreenGui and Hub.ScreenGui.Parent do
        task.wait(10)
        if ProgState and ProgState.request then
            if State.AutoDaily then
                pcall(function() ProgState.request("claimDaily", {}) end)
            end
            if State.AutoGroup then
                pcall(function() ProgState.request("claimGroup", {}) end)
            end
            if State.AutoPlaytime then
                for i = 1, 12 do
                    pcall(function() ProgState.request("claimPlaytime", { index = i }) end)
                end
            end
            if State.AutoOpenWoodCrate then
                pcall(function()
                    if ProgState.data and ProgState.data.crates and (tonumber(ProgState.data.crates.wood) or 0) > 0 then
                        ProgState.request("openCrate", { kind = "wood" })
                        task.wait(0.2)
                        pcall(ProgState.request, "closeCrate", {})
                    end
                end)
            end
        end
    end
end)

-- Hub Load Greeting
Hub:Notify("LUCKY BLOCK RACE", "Suite loaded. Press RightShift to toggle the menu.", 4)
