--[[
    ══════════════════════════════════════════════════════════════════════
    POTASSIUM HUB — FLOATING MONOCHROME MASTER LOADER
    ══════════════════════════════════════════════════════════════════════
    Repository : https://github.com/goggi22/potassium-hub
    Author     : goggi22
    Platform   : Potassium Executor / Luau Environment
    
    Quick Execution:
      loadstring(game:HttpGet("https://raw.githubusercontent.com/goggi22/potassium-hub/main/loader.luau"))()
    
    Upgrades:
      • Shared floating monochrome interface with local source overrides
      • Cache-Buster on all raw GitHub HttpGet requests (prevents stale client cache)
      • Dual Detection: Matches both game.PlaceId and game.GameId (Universe ID)
      • Unified Panic / Unload System: [End] key unloads any running suite immediately
    ══════════════════════════════════════════════════════════════════════
]]

local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local PlaceId = game.PlaceId
local GameId = game.GameId -- Universe ID

local env = (type(getgenv) == "function" and getgenv()) or _G
local BaseURL = env.PotassiumBaseURL or "https://raw.githubusercontent.com/goggi22/potassium-hub/main/"
if env.PotassiumHub and type(env.PotassiumHub.Unload) == "function" then
    pcall(env.PotassiumHub.Unload)
end

-- Cache-Buster Helper
local function CacheBust(url)
    local sep = url:find("%?") and "&" or "?"
    return url .. sep .. "nocache=" .. tostring(os.time()) .. "_" .. tostring(math.random(10000, 99999))
end

-- Supported Experience Registry (Supports UniverseIds & PlaceIds)
local GameRegistry = {
    {
        Id = "steal_baddies",
        Name = "Jump To Steal Baddies!",
        UniverseIds = { 10769344844 },
        PlaceIds = { 121362092826008 },
        Script = "games/steal_baddies.luau",
        Icon = "🥷"
    },
    {
        Id = "lucky_islands",
        Name = "Lucky Islands",
        UniverseIds = { 6265007289 },
        PlaceIds = { 18134283205 },
        Script = "games/lucky_islands.luau",
        Icon = "🍀"
    },
    {
        Id = "towers_of_fortune",
        Name = "Towers of Fortune",
        UniverseIds = { 3724395896, 10773001670 },
        PlaceIds = { 108114331578868, 8872596853 },
        Script = "games/towers_of_fortune.luau",
        Icon = "🏰"
    },
    {
        Id = "voxel_wars",
        Name = "Voxel Wars",
        UniverseIds = { 10773416193 },
        PlaceIds = { 78884249003161 },
        Script = "games/voxel_wars.luau",
        Icon = "🎖️"
    },
    {
        Id = "flick",
        Name = "[FPS] Flick",
        UniverseIds = { 8795154789 },
        PlaceIds = { 136801880565837 },
        Script = "games/flick.luau",
        Icon = "⚡"
    },
    {
        Id = "texas_granny",
        Name = "Texas Granny",
        UniverseIds = { 6625841029 },
        PlaceIds = { 99507719593544, 128897979987102 },
        Script = "games/texas_granny.luau",
        Icon = "👵"
    },
    {
        Id = "fling_arena",
        Name = "Fling Arena 💥",
        UniverseIds = { 10772462583 },
        PlaceIds = { 117273975798730 },
        Script = "games/fling_arena.luau",
        Icon = "💥"
    },
    {
        Id = "khrushchyovka",
        Name = "Хрущёвка 🎃 [Ужасы]",
        UniverseIds = { 2873491823 },
        PlaceIds = { 82115753075808, 8974581290 },
        Script = "games/khrushchyovka.luau",
        Icon = "🏢"
    },
    {
        Id = "kit_pvp_1_8",
        Name = "[⚔️] 1.8 KIT PVP",
        UniverseIds = { 2618305829 },
        PlaceIds = { 72393956865647 },
        Script = "games/kit_pvp_1_8.luau",
        Icon = "⚔️"
    },
    {
        Id = "kit_pvp_ffa",
        Name = "[⚔️] Kit PVP FFA",
        UniverseIds = { 10774244015 },
        PlaceIds = { 75260404327641 },
        Script = "games/kit_pvp_ffa.luau",
        Icon = "🤺"
    },
    {
        Id = "lucky_block_race",
        Name = "Lucky Block Race",
        UniverseIds = { 10774987471 },
        PlaceIds = { 94106144703688 },
        Script = "games/lucky_block_race.luau",
        Icon = "🏁"
    },
    {
        Id = "sword_vs_platforms",
        Name = "[🌳] +1 Sword Vs Platforms",
        UniverseIds = { 10768385990 },
        PlaceIds = { 96222041874857 },
        Script = "games/sword_vs_platforms.luau",
        Icon = "🗡️"
    },
}

-- Monochrome loader notification
local function ShowToast(titleText, subtitleText, iconText, duration)
    pcall(function()
        local guiParent = CoreGui
        if type(gethui) == "function" then
            local ok, h = pcall(gethui)
            if ok and h then guiParent = h end
        end

        local sg = guiParent:FindFirstChild("PotassiumToastGui") or Instance.new("ScreenGui")
        sg.Name = "PotassiumToastGui"
        sg.ResetOnSpawn = false
        sg.Parent = guiParent

        local card = Instance.new("Frame")
        card.Size = UDim2.new(0, 316, 0, 64)
        card.Position = UDim2.new(1, 20, 1, -85)
        card.BackgroundColor3 = Color3.fromRGB(18, 20, 24)
        card.BackgroundTransparency = 0.04
        card.BorderSizePixel = 0
        card.Parent = sg

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 16)
        corner.Parent = card

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(38, 40, 44)
        stroke.Thickness = 1
        stroke.Transparency = 0
        stroke.Parent = card

        local iconBg = Instance.new("Frame")
        iconBg.Size = UDim2.fromOffset(38, 38)
        iconBg.Position = UDim2.fromOffset(12, 13)
        iconBg.BackgroundColor3 = Color3.fromRGB(29, 30, 34)
        iconBg.BorderSizePixel = 0
        iconBg.Parent = card

        local icCorner = Instance.new("UICorner")
        icCorner.CornerRadius = UDim.new(0, 12)
        icCorner.Parent = iconBg

        local icon = Instance.new("TextLabel")
        icon.Size = UDim2.fromScale(1, 1)
        icon.BackgroundTransparency = 1
        icon.Font = Enum.Font.BuilderSansBold
        icon.Text = "K"
        icon.TextColor3 = Color3.fromRGB(243, 245, 249)
        icon.TextSize = 19
        icon.Parent = iconBg

        local title = Instance.new("TextLabel")
        title.Position = UDim2.new(0, 60, 0, 12)
        title.Size = UDim2.new(1, -68, 0, 20)
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.BuilderSansBold
        title.Text = titleText
        title.TextColor3 = Color3.fromRGB(243, 245, 249)
        title.TextSize = 13
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.Parent = card

        local sub = Instance.new("TextLabel")
        sub.Position = UDim2.new(0, 60, 0, 33)
        sub.Size = UDim2.new(1, -68, 0, 18)
        sub.BackgroundTransparency = 1
        sub.Font = Enum.Font.BuilderSans
        sub.Text = subtitleText
        sub.TextColor3 = Color3.fromRGB(174, 175, 179)
        sub.TextSize = 11
        sub.TextXAlignment = Enum.TextXAlignment.Left
        sub.Parent = card

        TweenService:Create(card, TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Position = UDim2.new(1, -334, 1, -85)
        }):Play()

        task.delay(duration or 3.5, function()
            local outTween = TweenService:Create(card, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
                Position = UDim2.new(1, 20, 1, -85)
            })
            outTween:Play()
            outTween.Completed:Connect(function()
                card:Destroy()
            end)
        end)
    end)
end

-- Resolve target experience
local function ResolveExperience()
    for _, entry in ipairs(GameRegistry) do
        if table.find(entry.PlaceIds, PlaceId) then
            return entry
        end
        if GameId and GameId ~= 0 and table.find(entry.UniverseIds, GameId) then
            return entry
        end
    end
    return nil
end

-- Master Hub Controller
local PotassiumHub = {
    Version = "4.0.0",
    Theme = "Potassium Monochrome",
    Registry = GameRegistry,
    ActiveSuite = nil,
    Connections = {},
}

function PotassiumHub.ExecuteRaw(relPath, label)
    if PotassiumHub._Unloaded then return false end
    local executingThread = coroutine.running()
    PotassiumHub._ExecutingThread = executingThread
    local targetUrl = CacheBust(BaseURL .. relPath)
    local ok, content = pcall(function()
        if env.PotassiumSources and env.PotassiumSources[relPath] then return env.PotassiumSources[relPath] end
        return game:HttpGet(targetUrl)
    end)
    if not ok or not content or #content == 0 then
        PotassiumHub._ExecutingThread = nil
        ShowToast("Fetch Failed", "Could not retrieve " .. relPath, "❌", 4)
        return false
    end

    local loadOk, fn = pcall(loadstring, content)
    if not loadOk or not fn then
        PotassiumHub._ExecutingThread = nil
        ShowToast("Compile Error", "Syntax error in " .. relPath, "❌", 4)
        return false
    end

    if PotassiumHub._Unloaded then return false end
    local execOk, res = pcall(fn)
    if PotassiumHub._ExecutingThread == executingThread then PotassiumHub._ExecutingThread = nil end
    if PotassiumHub._Unloaded then
        if type(res) == "table" then
            local cleanup = res.Unload or res.Destroy
            if type(cleanup) == "function" then pcall(cleanup, res) end
        end
        return false
    end
    if not execOk then
        ShowToast("Runtime Error", tostring(res):sub(1, 35), "⚠️", 4)
        return false
    end

    PotassiumHub.ActiveSuite = res
    return true
end

function PotassiumHub.Unload()
    if PotassiumHub._Unloaded then return end
    PotassiumHub._Unloaded = true
    local currentThread = coroutine.running()
    for _, thread in pairs({PotassiumHub._InitThread, PotassiumHub._ExecutingThread}) do
        if thread ~= currentThread then pcall(task.cancel, thread) end
    end
    PotassiumHub._InitThread, PotassiumHub._ExecutingThread = nil, nil
    local suite = PotassiumHub.ActiveSuite
    PotassiumHub.ActiveSuite = nil
    if suite then
        if typeof(suite.Unload) == "function" then
            pcall(suite.Unload, suite)
        elseif typeof(suite.Destroy) == "function" then
            pcall(suite.Destroy, suite)
        end
    end

    if env._LiquidGlassUIInstance then
        pcall(function() env._LiquidGlassUIInstance:Destroy() end)
        env._LiquidGlassUIInstance = nil
    end

    local cleanupKeys = {
        "_VWSakuraCleanup",
        "_FlickSakuraCleanup",
        "_PoFSakuraCleanup",
    }
    for _, key in ipairs(cleanupKeys) do
        if type(env[key]) == "function" then
            pcall(env[key])
            env[key] = nil
        end
    end

    if env._KitPvPInstance and typeof(env._KitPvPInstance.Unload) == "function" then
        pcall(function() env._KitPvPInstance:Unload() end)
        env._KitPvPInstance = nil
    end
    if env._SwordVsPlatformsSuite and typeof(env._SwordVsPlatformsSuite.Unload) == "function" then
        pcall(function() env._SwordVsPlatformsSuite:Unload() end)
        env._SwordVsPlatformsSuite = nil
    end
    if env.StealBaddiesInstance and typeof(env.StealBaddiesInstance.Destroy) == "function" then
        pcall(function() env.StealBaddiesInstance:Destroy() end)
        env.StealBaddiesInstance = nil
    end
    if env.UniversalPotassiumInstance and typeof(env.UniversalPotassiumInstance.Destroy) == "function" then
        pcall(function() env.UniversalPotassiumInstance:Destroy() end)
        env.UniversalPotassiumInstance = nil
    end

    for _, conn in ipairs(PotassiumHub.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    PotassiumHub.Connections = {}

    ShowToast("Hub Unloaded", "Detached all hooks and interfaces.", "🌸", 2.5)
end

function PotassiumHub.Init()
    if PotassiumHub._Unloaded then return end
    PotassiumHub._InitThread = coroutine.running()
    local panicConn = UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe or UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == Enum.KeyCode.End then
            PotassiumHub.Unload()
        end
    end)
    table.insert(PotassiumHub.Connections, panicConn)

    if not env.PotassiumUI then
        local ok, result = pcall(function()
            local source = game:HttpGet(CacheBust(BaseURL .. "src/ui/liquid_glass.luau"))
            local chunk, message = loadstring(source, "PotassiumUI")
            assert(chunk, message)
            return chunk()
        end)
        if not ok then
            ShowToast("Interface unavailable", tostring(result):sub(1, 80), "K", 4)
            PotassiumHub.Unload()
            return
        end
        env.PotassiumUI = result
        env.LiquidGlass = result
    end
    if PotassiumHub._Unloaded then return end

    local matched = ResolveExperience()
    if matched then
        ShowToast(
            "Game Detected!",
            matched.Name .. " / Potassium",
            "🌸",
            3.5
        )
        task.wait(0.35)
        PotassiumHub.ExecuteRaw(matched.Script, matched.Name)
    else
        ShowToast(
            "Universal Mode",
            "Place: " .. tostring(PlaceId) .. " / Universal",
            "🌸",
            3.5
        )
        task.wait(0.35)
        PotassiumHub.ExecuteRaw("games/universal.luau", "Universal")
    end
    PotassiumHub._InitThread = nil
end

env.PotassiumHub = PotassiumHub

task.spawn(PotassiumHub.Init)

return PotassiumHub
