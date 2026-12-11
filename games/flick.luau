-- [FPS] Flick — Potassium floating interface
-- PlaceId: 136801880565837 | GameId: 8795154789

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env._FlickSakuraCleanup) == "function" then
	pcall(env._FlickSakuraCleanup)
end

local PotassiumUI = env.PotassiumUI
if not PotassiumUI then
	local url = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"
	local cacheBust = "?t=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
	PotassiumUI = loadstring(game:HttpGet(url .. cacheBust))()
end

-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local VirtualUser = nil
pcall(function()
	VirtualUser = game:GetService("VirtualUser")
end)

-- Game Modules
local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local WeaponsFolder = SharedFolder and SharedFolder:FindFirstChild("Weapons")
local ClientFolder = WeaponsFolder and WeaponsFolder:FindFirstChild("Client")
local CameraHandlerMod = nil
pcall(function()
	if ClientFolder and ClientFolder:FindFirstChild("CameraHandler") then
		CameraHandlerMod = require(ClientFolder.CameraHandler)
	end
end)

-- Snapshot Lighting
local origLighting = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	FogEnd = Lighting.FogEnd,
	GlobalShadows = Lighting.GlobalShadows,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
}

-- Config Persistence
local CONFIG_DIR = "sakura_configs"
local CONFIG_PATH = string.format("%s/FlickSuite_%d.json", CONFIG_DIR, game.GameId)

local function defaultCfg()
	return {
		aimEnabled = false,
		aimHoldRMB = true,
		aimFov = 130,
		aimSmooth = 0.25,
		aimBone = "Upper",
		aimVisCheck = true,
		aimBots = true,
		showFov = true,
		noRecoil = false,
		espChams = false,
		espNames = false,
		espHealth = false,
		espWeapon = false,
		espDist = false,
		espBots = true,
		fullbright = false,
		antiAfk = true,
		menuKey = "RightShift",
		panicKey = "End",
	}
end

local cfg = defaultCfg()
local function loadCfg()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	pcall(function()
		if not isfile(CONFIG_PATH) then return end
		local decoded = HttpService:JSONDecode(readfile(CONFIG_PATH))
		if type(decoded) ~= "table" then return end
		local defs = defaultCfg()
		for k, defVal in pairs(defs) do
			if type(decoded[k]) == type(defVal) then
				cfg[k] = decoded[k]
			end
		end
	end)
end

local function saveCfg()
	if type(writefile) ~= "function" then return end
	pcall(function()
		if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(CONFIG_DIR) then
			makefolder(CONFIG_DIR)
		end
		writefile(CONFIG_PATH, HttpService:JSONEncode(cfg))
	end)
end

loadCfg()

-- Lifecycle
local conns = {}
local function track(c)
	table.insert(conns, c)
	return c
end

local restoreHooks = {}
local panicHidden = false
local panicMinimized = false
local activeRebind = nil
local ScreenGui, FovCircle, overlayFolder
local Hub
local uiRefreshers = {}
local refreshingUI = false
local bindingChangedAt = -math.huge

local FONT_SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)

-- Keep the existing gameplay overlay colors.
local M3 = {
	primary = Color3.fromRGB(244, 167, 196),
	onPrimaryCont = Color3.fromRGB(252, 222, 234),
	botCol = Color3.fromRGB(255, 196, 130),
}

-- ============================================================================
-- ENGINE LOGIC (Flick)
-- ============================================================================

local function isInPlay(plr)
	if not plr or plr == LocalPlayer then return false end
	if plr.Team and plr.Team.Name == "Lobby" then return false end
	return true
end

local function resolveTargetPart(model)
	if cfg.aimBone == "Upper" then
		return model:FindFirstChild("He" .. "ad") or model:FindFirstChild("UpperTorso") or model.PrimaryPart
	end
	return model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model.PrimaryPart
end

local visParams = RaycastParams.new()
visParams.FilterType = Enum.RaycastFilterType.Exclude
visParams.IgnoreWater = true

local function hasLineOfSight(origin, targetPart, targetModel)
	local exclude = { LocalPlayer.Character, targetModel }
	local bs = workspace:FindFirstChild("bulletStorage")
	local he = workspace:FindFirstChild("HitEffect")
	if bs then table.insert(exclude, bs) end
	if he then table.insert(exclude, he) end
	visParams.FilterDescendantsInstances = exclude
	local res = workspace:Raycast(origin, targetPart.Position - origin, visParams)
	return res == nil
end

local function findNearestTarget()
	local cam = workspace.CurrentCamera
	if not cam then return nil end
	local center = cam.ViewportSize * 0.5
	local bestPart, bestDist = nil, cfg.aimFov

	local function checkModel(m)
		if not m or not m.Parent then return end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		local part = resolveTargetPart(m)
		if not part then return end
		local sp, onScreen = cam:WorldToViewportPoint(part.Position)
		if not onScreen or sp.Z <= 0 then return end
		local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
		if d > bestDist then return end
		if cfg.aimVisCheck and not hasLineOfSight(cam.CFrame.Position, part, m) then return end
		bestDist = d
		bestPart = part
	end

	for _, p in ipairs(Players:GetPlayers()) do
		if isInPlay(p) and p.Character then
			checkModel(p.Character)
		end
	end

	if cfg.aimBots then
		local bots = workspace:FindFirstChild("Bots")
		if bots then
			for _, b in ipairs(bots:GetChildren()) do
				if b:IsA("Model") then
					checkModel(b)
				end
			end
		end
	end

	return bestPart
end

-- No Recoil hook via CameraHandler.accelerate
if type(CameraHandlerMod) == "table" and type(CameraHandlerMod.accelerate) == "function" then
	local origAccel = CameraHandlerMod.accelerate
	CameraHandlerMod.accelerate = function(self, ...)
		if cfg.noRecoil then return end
		return origAccel(self, ...)
	end
	table.insert(restoreHooks, function()
		CameraHandlerMod.accelerate = origAccel
	end)
end

-- Fullbright
local function applyFullbright(on)
	if on then
		Lighting.Brightness = 2.4
		Lighting.ClockTime = 14
		Lighting.FogEnd = 100000
		Lighting.GlobalShadows = false
		Lighting.Ambient = Color3.fromRGB(205, 205, 205)
		Lighting.OutdoorAmbient = Color3.fromRGB(205, 205, 205)
	else
		Lighting.Brightness = origLighting.Brightness
		Lighting.ClockTime = origLighting.ClockTime
		Lighting.FogEnd = origLighting.FogEnd
		Lighting.GlobalShadows = origLighting.GlobalShadows
		Lighting.Ambient = origLighting.Ambient
		Lighting.OutdoorAmbient = origLighting.OutdoorAmbient
	end
end

-- Anti-AFK
track(LocalPlayer.Idled:Connect(function()
	if not cfg.antiAfk or not VirtualUser then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end))

-- Granular Visuals (Players in Play + Bots)
local trackedEntries = {}
local function clearEntry(model)
	local e = trackedEntries[model]
	if not e then return end
	if e.hl then pcall(function() e.hl:Destroy() end) end
	if e.bb then pcall(function() e.bb:Destroy() end) end
	trackedEntries[model] = nil
end

local function clearAllOverlays()
	for m in pairs(trackedEntries) do
		clearEntry(m)
	end
	if overlayFolder then overlayFolder:ClearAllChildren() end
end

local function anyVisualEnabled()
	return (not panicHidden) and (cfg.espChams or cfg.espNames or cfg.espHealth or cfg.espWeapon or cfg.espDist)
end

local function updateOverlays()
	if not overlayFolder then return end
	if not anyVisualEnabled() then
		clearAllOverlays()
		return
	end

	local valid = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if isInPlay(p) and p.Character then
			valid[p.Character] = { name = p.DisplayName or p.Name, isBot = false }
		end
	end
	if cfg.espBots then
		local bots = workspace:FindFirstChild("Bots")
		if bots then
			for _, b in ipairs(bots:GetChildren()) do
				if b:IsA("Model") then
					valid[b] = { name = "[BOT] " .. b.Name, isBot = true }
				end
			end
		end
	end

	for m in pairs(trackedEntries) do
		if not valid[m] or not m.Parent then
			clearEntry(m)
		end
	end

	local myChar = LocalPlayer.Character
	local myAnchor = myChar and (myChar.PrimaryPart or myChar:FindFirstChild("Torso") or myChar:FindFirstChild("UpperTorso"))

	for m, meta in pairs(valid) do
		local hum = m:FindFirstChildOfClass("Humanoid")
		local anchor = m.PrimaryPart or m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")
		if not anchor or not hum or hum.Health <= 0 then
			clearEntry(m)
		else
			local e = trackedEntries[m]
			if not e then
				e = {}
				trackedEntries[m] = e
			end
			local col = meta.isBot and M3.botCol or M3.primary

			if cfg.espChams then
				if not e.hl or not e.hl.Parent then
					local hl = Instance.new("Highlight")
					hl.Name = "SakuraHL"
					hl.Adornee = m
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.FillColor = col
					hl.OutlineColor = M3.onPrimaryCont
					hl.FillTransparency = 0.62
					hl.OutlineTransparency = 0.12
					hl.Parent = overlayFolder
					e.hl = hl
				end
			elseif e.hl then
				e.hl:Destroy()
				e.hl = nil
			end

			local wantText = cfg.espNames or cfg.espHealth or cfg.espWeapon or cfg.espDist
			if wantText then
				if not e.bb or not e.bb.Parent then
					local bb = Instance.new("BillboardGui")
					bb.Name = "SakuraTag"
					bb.Adornee = anchor
					bb.AlwaysOnTop = true
					bb.Size = UDim2.fromOffset(200, 40)
					bb.StudsOffset = Vector3.new(0, 3.2, 0)
					bb.Active = false
					bb.Parent = overlayFolder

					local lbl = Instance.new("TextLabel")
					lbl.Name = "Info"
					lbl.BackgroundTransparency = 1
					lbl.Size = UDim2.fromScale(1, 1)
					lbl.FontFace = FONT_SANS
					lbl.TextSize = 12
					lbl.TextColor3 = col
					lbl.TextStrokeTransparency = 0.3
					lbl.TextStrokeColor3 = Color3.fromRGB(16, 10, 14)
					lbl.Active = false
					lbl.Parent = bb

					e.bb = bb
					e.lbl = lbl
				else
					e.bb.Adornee = anchor
				end

				local parts = {}
				if cfg.espNames then
					table.insert(parts, meta.name)
				end
				if cfg.espHealth then
					table.insert(parts, string.format("%.0f/%.0f", hum.Health, hum.MaxHealth))
				end
				if cfg.espWeapon then
					local tool = m:FindFirstChildOfClass("Tool")
					if tool then table.insert(parts, tool.Name) end
				end
				if cfg.espDist and myAnchor then
					table.insert(parts, string.format("%.0fm", (anchor.Position - myAnchor.Position).Magnitude))
				end
				e.lbl.Text = table.concat(parts, " · ")
			elseif e.bb then
				e.bb:Destroy()
				e.bb = nil
				e.lbl = nil
			end
		end
	end
end

-- ============================================================================
-- SHARED POTASSIUM UI & GAMEPLAY OVERLAYS
-- ============================================================================

local guiParent = CoreGui
if type(gethui) == "function" then
	local ok, h = pcall(gethui)
	if ok and h then guiParent = h end
elseif LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui") then
	guiParent = LocalPlayer.PlayerGui
end

ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "FlickSuiteOverlays"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 120
ScreenGui.Parent = guiParent

overlayFolder = Instance.new("Folder")
overlayFolder.Name = "SakuraOverlays"
overlayFolder.Parent = ScreenGui

FovCircle = Instance.new("Frame")
FovCircle.Name = "FovRing"
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.fromScale(0.5, 0.5)
FovCircle.Size = UDim2.fromOffset(260, 260)
FovCircle.BackgroundTransparency = 1
FovCircle.Active = false
FovCircle.Selectable = false
FovCircle.Visible = false
FovCircle.Parent = ScreenGui
local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = FovCircle
local fovStroke = Instance.new("UIStroke")
fovStroke.Color = M3.primary
fovStroke.Transparency = 0.45
fovStroke.Thickness = 1.5
fovStroke.Parent = FovCircle

Hub = PotassiumUI.new({
	Title = "Flick Suite",
	Subtitle = "Aim & Visuals",
	Keybind = Enum.KeyCode.Unknown,
	PanicKey = Enum.KeyCode.Unknown,
	ConfigFolder = "FlickSuite",
})
Hub.Keybind = nil
Hub.PanicKey = nil
Hub:SetStatus("Ready · Config auto-saved")

local function setStatus(msg)
	Hub:SetStatus(msg)
end

local function rememberControl(control, cfgKey)
	table.insert(uiRefreshers, function()
		(control.SetExact or control.Set)(cfg[cfgKey])
	end)
	return control
end

local function changeSetting(cfgKey, value, onChanged)
	if refreshingUI then
		value = cfg[cfgKey]
	else
		cfg[cfgKey] = value
		saveCfg()
	end
	if onChanged then onChanged(value) end
end

local function addSwitch(tab, title, description, cfgKey, onChanged, favorite)
	return rememberControl(tab:AddToggle(title, cfg[cfgKey], function(value)
		changeSetting(cfgKey, value, onChanged)
	end, cfgKey, { Description = description, Favorite = favorite == true }), cfgKey)
end

local function addSlider(tab, title, cfgKey, min, max, step, suffix)
	return rememberControl(tab:AddSlider(title, min, max, cfg[cfgKey], function(value)
		changeSetting(cfgKey, value)
	end, cfgKey, { Step = step, Suffix = suffix }), cfgKey)
end

local function addKeybind(tab, title, cfgKey)
	local control = rememberControl(tab:AddKeybind(title, cfg[cfgKey], function(key)
		local name = typeof(key) == "EnumItem" and key.Name or tostring(key)
		if name == "Unknown" or name == "Escape" then name = "None" end
		changeSetting(cfgKey, name)
		if not refreshingUI then
			bindingChangedAt = os.clock()
			setStatus("Keybind updated: " .. name)
		end
	end, cfgKey), cfgKey)
	local bindButton = control.Frame:FindFirstChildWhichIsA("GuiButton", true)
	if bindButton then
		track(bindButton.Activated:Connect(function() activeRebind = control end))
	end
	return control
end

local function buildCombatTab(tab)
	tab:AddSection("Aim Assist")
	addSwitch(tab, "Aim Assist (Camera)", "Smooth camera tracking in FOV", "aimEnabled", function(on)
		setStatus(on and "Aim Assist ON" or "Aim Assist OFF")
	end, true)
	addSwitch(tab, "Require Right-Click (ADS)", "Active only while holding RMB", "aimHoldRMB")
	addSwitch(tab, "Visibility Check", "Ignore targets behind map walls", "aimVisCheck")
	addSwitch(tab, "Include Bots", "Target workspace.Bots models too", "aimBots")
	rememberControl(tab:AddDropdown("Target Zone", { "Upper", "Center" }, cfg.aimBone, function(value)
		changeSetting("aimBone", value)
	end, "aimBone"), "aimBone")
	addSlider(tab, "Aim FOV", "aimFov", 40, 380, 10, "px")
	addSlider(tab, "Smoothness", "aimSmooth", 0.05, 1.0, 0.05, "")
	addSwitch(tab, "Show FOV Circle", "Non-blocking screen ring", "showFov")
	tab:AddSection("Weapon")
	addSwitch(tab, "No Recoil", "Disables CameraHandler kick impulse", "noRecoil", function(on)
		setStatus(on and "No Recoil ON" or "No Recoil OFF")
	end)
end

local function buildVisualsTab(tab)
	tab:AddSection("Player & Bot Overlays")
	addSwitch(tab, "Chams (Highlight)", "Through-wall silhouette on fighters", "espChams", updateOverlays, true)
	addSwitch(tab, "Show Names", "Display name above target", "espNames", updateOverlays)
	addSwitch(tab, "Show Health", "Current HP / MaxHP", "espHealth", updateOverlays)
	addSwitch(tab, "Show Weapon", "Displays equipped gun or melee", "espWeapon", updateOverlays)
	addSwitch(tab, "Show Distance", "Distance in meters", "espDist", updateOverlays)
	addSwitch(tab, "Include Bots", "Highlight workspace.Bots too", "espBots", updateOverlays)
	tab:AddSection("Environment")
	addSwitch(tab, "Fullbright", "Removes darkness & fog (restores on off)", "fullbright", applyFullbright)
end

local function buildMiscTab(tab, doCleanup)
	tab:AddSection("Session")
	addSwitch(tab, "Anti-AFK", "Prevents idle kick via VirtualUser", "antiAfk")
	tab:AddSection("Hotkeys")
	addKeybind(tab, "Menu Toggle Key", "menuKey")
	addKeybind(tab, "Panic Hide Key", "panicKey")
	tab:AddLabel("Press Escape while rebinding to clear a key.")
	tab:AddSection("Configuration & Cleanup")
	tab:AddLabel("Ready · Config auto-saved")
	tab:AddButton("Reset", function()
		for key, value in pairs(defaultCfg()) do cfg[key] = value end
		refreshingUI = true
		for _, refresh in ipairs(uiRefreshers) do pcall(refresh) end
		refreshingUI = false
		saveCfg()
		applyFullbright(cfg.fullbright)
		updateOverlays()
		setStatus("Defaults restored")
	end)
	tab:AddButton("Unload Script & Restore All", doCleanup)
end

-- Cleanup
local cleanedUp = false
local function cleanupSuite()
	if cleanedUp then return end
	cleanedUp = true
	applyFullbright(false)
	clearAllOverlays()

	for _, fn in ipairs(restoreHooks) do
		pcall(fn)
	end
	table.clear(restoreHooks)

	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(conns)

	if ScreenGui then
		pcall(function() ScreenGui:Destroy() end)
		ScreenGui = nil
	end
	env._FlickSakuraCleanup = nil
end
Hub:OnUnload(cleanupSuite)

local function cleanup()
	Hub:Unload()
end
env._FlickSakuraCleanup = cleanup

-- Instantiate Tabs
local combatPage = Hub:CreateTab("Combat", "combat")
local visualsPage = Hub:CreateTab("Visuals", "visuals")
local miscPage = Hub:CreateTab("Settings", "settings")

buildCombatTab(combatPage)
buildVisualsTab(visualsPage)
buildMiscTab(miscPage, cleanup)
combatPage:Select()

if cfg.fullbright then applyFullbright(true) end
updateOverlays()

-- Controls
track(UserInputService.InputBegan:Connect(function(inp, gpe)
	if activeRebind then
		if inp.UserInputType == Enum.UserInputType.Keyboard then
			local control = activeRebind
			activeRebind = nil
			local key = inp.KeyCode == Enum.KeyCode.Escape and Enum.KeyCode.Unknown or inp.KeyCode
			if control.Get() ~= key then control.Set(key) end
		end
		return
	end
	if gpe or UserInputService:GetFocusedTextBox() then return end
	if os.clock() - bindingChangedAt < 0.1 then return end
	if inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local name = inp.KeyCode.Name

	if name == cfg.panicKey and cfg.panicKey ~= "None" then
		panicHidden = not panicHidden
		Hub.ScreenGui.Enabled = not panicHidden
		if panicHidden then
			panicMinimized = Hub.MiniPill.Visible
			FovCircle.Visible = false
			clearAllOverlays()
		else
			if not panicMinimized then Hub:SetVisible(true) end
			updateOverlays()
		end
	elseif name == cfg.menuKey and cfg.menuKey ~= "None" and not panicHidden then
		Hub:Toggle()
		if not Hub.Visible then Hub.MiniPill.Visible = false end
	end
end))

-- Main Loop
local overlayAccum = 0
track(RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera

	if cfg.aimEnabled and cfg.showFov and not panicHidden then
		local d = cfg.aimFov * 2
		FovCircle.Size = UDim2.fromOffset(d, d)
		FovCircle.Visible = true
	else
		FovCircle.Visible = false
	end

	if cfg.aimEnabled and cam and not UserInputService:GetFocusedTextBox() then
		local aiming = (not cfg.aimHoldRMB) or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		if aiming then
			local part = findNearestTarget()
			if part then
				local targetCF = CFrame.lookAt(cam.CFrame.Position, part.Position)
				local alpha = math.clamp(cfg.aimSmooth * math.min(dt * 60, 2), 0.02, 1)
				cam.CFrame = cam.CFrame:Lerp(targetCF, alpha)
			end
		end
	end

	if cfg.fullbright then
		Lighting.ClockTime = 14
		Lighting.Brightness = 2.4
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 100000
	end

	overlayAccum = overlayAccum + dt
	if overlayAccum >= 0.1 then
		overlayAccum = 0
		updateOverlays()
	end
end))

print(string.format("[FlickSuite] Ready | gui=%s | recoilHook=%s",
	ScreenGui:GetFullName(), tostring(type(CameraHandlerMod) == "table")))

return { Unload = cleanup, Destroy = cleanup }
