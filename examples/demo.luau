--[[
    ══════════════════════════════════════════════════════════════════════
    SAKURA ROSE × MATERIAL DESIGN 3 — DEMO & STANDALONE EXAMPLE
    ══════════════════════════════════════════════════════════════════════
    Usage:
      loadstring(game:HttpGet("https://raw.githubusercontent.com/goggi22/potassium-hub/main/examples/demo.luau"))()
    ══════════════════════════════════════════════════════════════════════
]]

local BaseURL = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/"
local function CacheBust(url)
    local sep = url:find("%?") and "&" or "?"
    return url .. sep .. "t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
end

local SakuraMD3 = loadstring(game:HttpGet(CacheBust(BaseURL .. "src/ui/liquid_glass.luau")))()
if getgenv then
    getgenv().LiquidGlass = SakuraMD3
end

local Hub = SakuraMD3.new({
    Title = "S A K U R A",
    Subtitle = "Sakura Rose • Material Design 3",
    Keybind = Enum.KeyCode.RightControl,
    PanicKey = Enum.KeyCode.End,
    ConfigFolder = "SakuraDemo",
    Size = UDim2.fromOffset(600, 400)
})

-- Tab 1: Overview
local tabMain = Hub:CreateTab("Overview", "✦")
tabMain:AddSection("Material You Status")
tabMain:AddToggle("Expanding Thumb Switch", true, function(v)
    print("[SakuraMD3] Switch toggled:", v)
end, "SheenToggle")

tabMain:AddToggle("Ambient Shadow Layer", true, function(v)
    Hub.Shadow.Visible = v
end, "ShadowToggle")

tabMain:AddSlider("Expressive Slider", 80, 140, 100, function(val)
    print("[SakuraMD3] Slider value:", val)
end, "ScaleSlider")

tabMain:AddDropdown("Tonal Surface", {"Sakura Rose (Hue 345)", "Blossom Container", "Velvet Plum"}, "Sakura Rose (Hue 345)", function(mode)
    print("[SakuraMD3] Selected Mode:", mode)
end, "ModeDropdown")

-- Tab 2: Settings & Controls
local tabControls = Hub:CreateTab("Controls", "⚙")
tabControls:AddSection("Presets & Config")
tabControls:AddButton("Save Current Config", function()
    Hub:SaveConfig("preset1")
end)
tabControls:AddButton("Load Saved Config", function()
    Hub:LoadConfig("preset1")
end)
tabControls:AddButton("AutoSave Toggle (10s)", function()
    Hub:AutoSave(true, 10)
    Hub:Notify("AutoSave", "Config will auto-save every 10 seconds.", 2.5)
end)

tabControls:AddSection("Actions")
tabControls:AddButton("Send MD3 Snackbar Toast", function()
    Hub:Notify("Sakura MD3", "Tonal surface rendered cleanly!", 3)
end)
tabControls:AddButton("Center Window Position", function()
    Hub.Main.Position = UDim2.fromScale(0.5, 0.5)
    Hub.Shadow.Position = UDim2.fromScale(0.5, 0.5)
    Hub:Notify("Surface Reset", "Position re-centered to viewport center.", 2.5)
end)

Hub:Notify("Sakura MD3 Loaded", "Press [RightControl] to toggle • [End] to unload.", 4)

return Hub
