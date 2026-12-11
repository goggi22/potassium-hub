-- Standalone interface showcase. Controls update this preview's state.
local env = (type(getgenv) == "function" and getgenv()) or _G
local UI = env.PotassiumUI
if not UI then
    local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau?t=" .. tostring(os.time())
    local source = game:HttpGet(url)
    local chunk, message = loadstring(source, "PotassiumUI")
    assert(chunk, message)
    UI = chunk()
end

local Hub = UI.new({
    Title = "POTASSIUM",
    Subtitle = "Interface preview / Current session",
    ConfigFolder = "PotassiumUIDemo",
    Keybind = Enum.KeyCode.RightControl,
    PanicKey = Enum.KeyCode.End,
    Size = UDim2.fromOffset(820, 650),
    Favorites = {"PreviewOverlay", "PreviewAssist", "PreviewFlight"},
})

local Visuals = Hub:CreateTab("Visuals")
Visuals:AddSection("Player overlay")
Visuals:AddToggle("Enable visuals", true, function(value)
    Hub:SetStatus(value and "Preview overlay enabled" or "Preview overlay disabled")
end, "PreviewOverlay", {Favorite = true, ShortLabel = "Visuals"})
Visuals:AddToggle("Bounding box", true, nil, "PreviewBoxes")
Visuals:AddDropdown("Box style", {"Corners", "Full box"}, "Corners", nil, "PreviewBoxStyle")
Visuals:AddToggle("Player names", true, nil, "PreviewNames")
Visuals:AddToggle("Health indicator", true, nil, "PreviewHealth")
Visuals:AddToggle("Distance", true, nil, "PreviewDistance")
Visuals:AddSlider("View distance", 10, 500, 300, nil, "PreviewRange", {Suffix = " m"})

Visuals:AddSection("Highlight colors")
Visuals:AddColorPicker("Visible", Color3.fromRGB(239, 105, 110), nil, "PreviewVisible")
Visuals:AddColorPicker("Occluded", Color3.fromRGB(163, 126, 216), nil, "PreviewOccluded")
Visuals:AddColorPicker("Teammates", Color3.fromRGB(116, 176, 208), nil, "PreviewTeammates")

Visuals:AddSection("Glow")
Visuals:AddToggle("Enable glow", false, nil, "PreviewGlow")
Visuals:AddSlider("Strength", 0.1, 1, 0.65, nil, "PreviewStrength", {Step = 0.01})
Visuals:AddSlider("Pulse speed", 0.1, 3, 1, nil, "PreviewPulse", {Step = 0.1, Suffix = "x"})

local Combat = Hub:CreateTab("Combat")
Combat:AddSection("Target settings")
Combat:AddToggle("Aim assist", false, nil, "PreviewAssist", {Favorite = true, ShortLabel = "Assist"})
Combat:AddDropdown("Target bone", {"Head", "Chest", "Legs"}, "Head", nil, "PreviewBone")
Combat:AddKeybind("Hold key", Enum.KeyCode.LeftShift, nil, "PreviewHold")
Combat:AddToggle("Visible only", true, nil, "PreviewVisibleOnly")
Combat:AddSlider("Field of view", 20, 400, 120, nil, "PreviewFOV", {Suffix = " px"})
Combat:AddSection("Smoothing")
Combat:AddSlider("Response", 1, 30, 8.5, nil, "PreviewSmoothing", {Step = 0.1, Suffix = "x"})
Combat:AddParagraph("Control preview", "These controls demonstrate pointer, keyboard and touch input. Values are local to this interface.")

local Movement = Hub:CreateTab("Movement")
Movement:AddSection("Movement settings")
Movement:AddToggle("Flight", false, nil, "PreviewFlight", {Favorite = true, ShortLabel = "Flight"})
Movement:AddSlider("Flight speed", 10, 200, 65, nil, "PreviewFlightSpeed", {Suffix = " studs/s"})
Movement:AddToggle("Custom speed", false, nil, "PreviewCustomSpeed")
Movement:AddSlider("Walk speed", 16, 120, 24, nil, "PreviewWalkSpeed")
Movement:AddSection("Input")
Movement:AddKeybind("Flight key", Enum.KeyCode.F, nil, "PreviewFlightKey")
Movement:AddParagraph("Compact dock", "The three chips below share the same values as their controls. Changes remain in sync across tabs and saved profiles.")

local Settings = Hub:CreateTab("Config")
Settings:AddSection("Configuration")
local profile = "default"
Settings:AddInput("Profile name", profile, function(value) profile = value end, "PreviewProfile")
Settings:AddButton("Save configuration", function()
    if not Hub:SaveConfig(profile) then Hub:Notify("Save unavailable", "A file-capable environment and a valid profile name are required.", 3) end
end)
Settings:AddButton("Load configuration", function()
    if not Hub:LoadConfig(profile) then Hub:Notify("Profile unavailable", "No saved profile found for this name.", 3) end
end)
Settings:AddToggle("Autosave", false, function(value) Hub:AutoSave(value, 10) end, "PreviewAutosave")
Settings:AddSection("Interface")
Settings:AddToggle("Animations", true, function(value) Hub.Animations = value end, "PreviewAnimations")
Settings:AddButton("Show notification", function() Hub:Notify("Potassium", "Your settings have been updated.", 3) end)
Settings:AddButton("Center workspace", function() Hub._Position = nil; Hub:_layout() end)
Settings:AddButton("Minimize", function() Hub:Minimize() end)
Settings:AddButton("Unload interface", function() Hub:Unload() end)

Hub:Notify("Potassium interface", "RightControl toggles the menu. End unloads the interface.", 4)
env.PotassiumUIDemo = Hub
return Hub
