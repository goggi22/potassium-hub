-- Voxel Wars — Potassium floating interface
-- PlaceId: 78884249003161 | GameId: 10773416193

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env._VWSakuraCleanup) == "function" then
	pcall(env._VWSakuraCleanup)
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

-- Game References
local GameFolder = ReplicatedStorage:FindFirstChild("Game")
local VoxelFolder = ReplicatedStorage:FindFirstChild("Voxel")
local GunRecoilMod, SmokeCloudMod = nil, nil
pcall(function()
	if VoxelFolder then
		if VoxelFolder:FindFirstChild("GunRecoil") then GunRecoilMod = require(VoxelFolder.GunRecoil) end
		if VoxelFolder:FindFirstChild("SmokeCloud") then SmokeCloudMod = require(VoxelFolder.SmokeCloud) end
	end
end)

-- Snapshot Lighting for clean restore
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
local CONFIG_PATH = string.format("%s/VoxelWars_%d.json", CONFIG_DIR, game.GameId)

local function defaultCfg()
	return {
		aimbotEnabled = false,
		aimbotHoldRMB = true,
		aimbotFov = 140,
		aimbotSmooth = 0.28,
		aimbotPart = "Head",
		aimbotVisCheck = true,
		aimbotBots = true,
		showFov = true,
		silentAim = false,
		noRecoil = false,
		noSpread = false,
		espChams = false,
		espNames = false,
		espHealth = false,
		espWeapon = false,
		espDist = false,
		espBots = true,
		espEnemyOnly = true,
		noSmoke = false,
		fullbright = false,
		speedEnabled = false,
		walkSpeed = 24,
		jumpEnabled = false,
		jumpPower = 55,
		infJump = false,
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

-- Lifecycle Tracking
local conns = {}
local function track(c)
	table.insert(conns, c)
	return c
end

local restoreHooks = {}
local panicHidden = false
local panicMinimized = false
local activeRebind = nil
local ScreenGui, FovCircle, espFolder
local Hub
local uiRefreshers = {}
local refreshingUI = false
local bindingChangedAt = -math.huge

local FONT_SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)

-- Keep the existing gameplay overlay colors.
local M3 = {
	onSurfaceVar = Color3.fromRGB(205, 174, 187),
	primary = Color3.fromRGB(244, 167, 196),
	onPrimaryCont = Color3.fromRGB(252, 222, 234),
	ally = Color3.fromRGB(145, 220, 185),
	botCol = Color3.fromRGB(255, 196, 130),
}

-- ============================================================================
-- VOXEL WARS ENGINE LOGIC
-- ============================================================================

local function isFFA()
	return GameFolder and GameFolder:GetAttribute("GunGame") == true
end

local function myTeamName()
	if LocalPlayer.Team and not LocalPlayer.Neutral then
		return LocalPlayer.Team.Name
	end
	return nil
end

local function isEnemyPlayer(plr)
	if not plr or plr == LocalPlayer then return false end
	if isFFA() then return true end
	local myT = myTeamName()
	if not myT or not plr.Team then return true end
	return plr.Team.Name ~= myT
end

local function isEnemyBot(botModel)
	if not botModel then return false end
	if isFFA() then return true end
	local myT = myTeamName()
	local bTeam = botModel:GetAttribute("Team")
	if not myT or not bTeam then return true end
	return bTeam ~= myT
end

local function getAimPart(model)
	if cfg.aimbotPart == "Head" then
		return model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
	end
	return model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head")
end

local visRayParams = RaycastParams.new()
visRayParams.FilterType = Enum.RaycastFilterType.Exclude
visRayParams.IgnoreWater = true

local function isVisible(origin, targetPart, targetModel)
	local exclude = { LocalPlayer.Character, targetModel }
	local botGuns = workspace:FindFirstChild("BotGuns")
	local voxelSmoke = workspace:FindFirstChild("VoxelSmoke")
	if botGuns then table.insert(exclude, botGuns) end
	if voxelSmoke then table.insert(exclude, voxelSmoke) end
	visRayParams.FilterDescendantsInstances = exclude
	local dir = targetPart.Position - origin
	local res = workspace:Raycast(origin, dir, visRayParams)
	return res == nil
end

local function findBestAimTarget(includeBots, checkVis, fovLimitPx)
	local cam = workspace.CurrentCamera
	if not cam then return nil, nil end
	local center = cam.ViewportSize * 0.5
	local bestPart, bestModel, bestDist = nil, nil, fovLimitPx

	local function consider(model, isBot)
		if not model or not model.Parent then return end
		if model:GetAttribute("Protected") == true then return end
		if isBot and model:GetAttribute("Alive") == false then return end
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		local part = getAimPart(model)
		if not part then return end

		local scrPos, onScreen = cam:WorldToViewportPoint(part.Position)
		if not onScreen or scrPos.Z <= 0 then return end
		local screenDist = (Vector2.new(scrPos.X, scrPos.Y) - center).Magnitude
		if screenDist > bestDist then return end
		if checkVis and not isVisible(cam.CFrame.Position, part, model) then return end

		bestDist = screenDist
		bestPart = part
		bestModel = model
	end

	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isEnemyPlayer(p) and p.Character then
			consider(p.Character, false)
		end
	end

	if includeBots then
		local botRigs = workspace:FindFirstChild("BotRigs")
		if botRigs then
			for _, b in ipairs(botRigs:GetChildren()) do
				if b:IsA("Model") and isEnemyBot(b) then
					consider(b, true)
				end
			end
		end
	end

	return bestPart, bestModel
end

-- 1. No Recoil hook (GunRecoil.shot & GunRecoil.step)
if type(GunRecoilMod) == "table" then
	local origShot = GunRecoilMod.shot
	local origStep = GunRecoilMod.step
	if type(origShot) == "function" then
		GunRecoilMod.shot = function(self, ...)
			if cfg.noRecoil then return end
			return origShot(self, ...)
		end
		table.insert(restoreHooks, function()
			GunRecoilMod.shot = origShot
		end)
	end
	if type(origStep) == "function" then
		GunRecoilMod.step = function(self, dt)
			if cfg.noRecoil then
				return 0, 0, 0
			end
			return origStep(self, dt)
		end
		table.insert(restoreHooks, function()
			GunRecoilMod.step = origStep
		end)
	end
end

-- 2. Silent Aim + No Spread hook via shared.VoxelSend
do
	local origVoxelSend = shared.VoxelSend
	shared.VoxelSend = function(remote, ...)
		local args = { ... }
		if (cfg.silentAim or cfg.noSpread) and typeof(remote) == "Instance" and remote:IsA("RemoteEvent") then
			local origin = args[1]
			local shotDir = args[2]
			if typeof(origin) == "Vector3" and typeof(shotDir) == "Vector3" then
				if cfg.silentAim then
					local part = findBestAimTarget(cfg.aimbotBots, cfg.aimbotVisCheck, cfg.aimbotFov)
					if part then
						local dir = (part.Position - origin)
						if dir.Magnitude > 0.05 then
							local u = dir.Unit
							args[2] = u
							if typeof(args[4]) == "Vector3" then
								args[4] = u
							end
						end
					end
				end
				if cfg.noSpread and type(args[5]) == "number" then
					args[5] = 0
				end
			end
		end
		if type(origVoxelSend) == "function" then
			return origVoxelSend(remote, table.unpack(args))
		end
		return remote:FireServer(table.unpack(args))
	end
	table.insert(restoreHooks, function()
		shared.VoxelSend = origVoxelSend
	end)
end

-- 3. Lighting / Fullbright & No Smoke
local function applyFullbright(on)
	if on then
		Lighting.Brightness = 2.5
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

local function clearSmokeEffect()
	if SmokeCloudMod and type(SmokeCloudMod.clear) == "function" then
		pcall(SmokeCloudMod.clear)
	end
	local vs = workspace:FindFirstChild("VoxelSmoke")
	if vs then
		for _, d in ipairs(vs:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Smoke") then
				d.Enabled = false
			elseif d:IsA("BasePart") then
				d.Transparency = 1
			end
		end
	end
end

-- 4. Movement & Infinite Jump & Anti-AFK
local origWS, origJP = 16, 50
local wsModified, jpModified = false, false

local function applyMovement()
	local ch = LocalPlayer.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if cfg.speedEnabled then
		if not wsModified then origWS = hum.WalkSpeed end
		hum.WalkSpeed = cfg.walkSpeed
		wsModified = true
	elseif wsModified then
		hum.WalkSpeed = origWS
		wsModified = false
	end

	if cfg.jumpEnabled then
		if not jpModified then origJP = hum.JumpPower end
		hum.UseJumpPower = true
		hum.JumpPower = cfg.jumpPower
		jpModified = true
	elseif jpModified then
		hum.JumpPower = origJP
		jpModified = false
	end
end

track(UserInputService.JumpRequest:Connect(function()
	if not cfg.infJump or UserInputService:GetFocusedTextBox() then return end
	local ch = LocalPlayer.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

track(LocalPlayer.Idled:Connect(function()
	if not cfg.antiAfk or not VirtualUser then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end))

-- 5. Granular ESP (Players + BotRigs)
local espEntries = {}
local function clearEspEntry(model)
	local e = espEntries[model]
	if not e then return end
	if e.hl then pcall(function() e.hl:Destroy() end) end
	if e.bb then pcall(function() e.bb:Destroy() end) end
	espEntries[model] = nil
end

local function clearAllEsp()
	for m in pairs(espEntries) do
		clearEspEntry(m)
	end
	if espFolder then espFolder:ClearAllChildren() end
end

local function anyEspEnabled()
	return (not panicHidden) and (cfg.espChams or cfg.espNames or cfg.espHealth or cfg.espWeapon or cfg.espDist)
end

local function updateEsp()
	if not espFolder then return end
	if not anyEspEnabled() then
		clearAllEsp()
		return
	end

	local valid = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and p.Character then
			local enemy = isEnemyPlayer(p)
			if (not cfg.espEnemyOnly) or enemy then
				valid[p.Character] = { name = p.DisplayName or p.Name, isEnemy = enemy, isBot = false }
			end
		end
	end

	if cfg.espBots then
		local botRigs = workspace:FindFirstChild("BotRigs")
		if botRigs then
			for _, b in ipairs(botRigs:GetChildren()) do
				if b:IsA("Model") and b:GetAttribute("Alive") ~= false then
					local enemy = isEnemyBot(b)
					if (not cfg.espEnemyOnly) or enemy then
						valid[b] = { name = "[BOT] " .. b.Name, isEnemy = enemy, isBot = true }
					end
				end
			end
		end
	end

	for m in pairs(espEntries) do
		if not valid[m] or not m.Parent then
			clearEspEntry(m)
		end
	end

	local myHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

	for m, meta in pairs(valid) do
		local hrp = m:FindFirstChild("HumanoidRootPart")
		local hum = m:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			clearEspEntry(m)
		else
			local e = espEntries[m]
			if not e then
				e = {}
				espEntries[m] = e
			end
			local isProt = m:GetAttribute("Protected") == true
			local col = (not meta.isEnemy) and M3.ally or (meta.isBot and M3.botCol or M3.primary)

			if cfg.espChams then
				if not e.hl or not e.hl.Parent then
					local hl = Instance.new("Highlight")
					hl.Name = "VWHL"
					hl.Adornee = m
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.OutlineColor = M3.onPrimaryCont
					hl.OutlineTransparency = 0.15
					hl.Parent = espFolder
					e.hl = hl
				end
				e.hl.FillColor = col
				e.hl.FillTransparency = isProt and 0.85 or 0.6
			elseif e.hl then
				e.hl:Destroy()
				e.hl = nil
			end

			local wantText = cfg.espNames or cfg.espHealth or cfg.espWeapon or cfg.espDist
			if wantText then
				if not e.bb or not e.bb.Parent then
					local bb = Instance.new("BillboardGui")
					bb.Name = "VWBB"
					bb.Adornee = hrp
					bb.AlwaysOnTop = true
					bb.Size = UDim2.fromOffset(200, 42)
					bb.StudsOffset = Vector3.new(0, 3.3, 0)
					bb.Active = false
					bb.Parent = espFolder

					local lbl = Instance.new("TextLabel")
					lbl.Name = "Info"
					lbl.BackgroundTransparency = 1
					lbl.Size = UDim2.fromScale(1, 1)
					lbl.FontFace = FONT_SANS
					lbl.TextSize = 12
					lbl.TextStrokeTransparency = 0.3
					lbl.TextStrokeColor3 = Color3.fromRGB(16, 10, 14)
					lbl.Active = false
					lbl.Parent = bb

					e.bb = bb
					e.lbl = lbl
				else
					e.bb.Adornee = hrp
				end

				e.lbl.TextColor3 = isProt and M3.onSurfaceVar or col
				local parts = {}
				if cfg.espNames then
					table.insert(parts, isProt and (meta.name .. " [Shield]") or meta.name)
				end
				if cfg.espHealth then
					table.insert(parts, string.format("%.0f/%.0f", hum.Health, hum.MaxHealth))
				end
				if cfg.espWeapon then
					local tool = m:FindFirstChildOfClass("Tool")
					if tool then table.insert(parts, tool.Name) end
				end
				if cfg.espDist and myHrp then
					table.insert(parts, string.format("%.0fm", (hrp.Position - myHrp.Position).Magnitude))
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
ScreenGui.Name = "VoxelWarsOverlays"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 120
ScreenGui.Parent = guiParent

espFolder = Instance.new("Folder")
espFolder.Name = "VoxelWarsESP"
espFolder.Parent = ScreenGui

FovCircle = Instance.new("Frame")
FovCircle.Name = "AimFovCircle"
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.fromScale(0.5, 0.5)
FovCircle.Size = UDim2.fromOffset(280, 280)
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
	Title = "Voxel Wars",
	Subtitle = "Combat & Visuals",
	Keybind = Enum.KeyCode.Unknown,
	PanicKey = Enum.KeyCode.Unknown,
	ConfigFolder = "VoxelWars",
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

local function addSlider(tab, title, cfgKey, min, max, step, suffix, onChanged)
	return rememberControl(tab:AddSlider(title, min, max, cfg[cfgKey], function(value)
		changeSetting(cfgKey, value, onChanged)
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
	tab:AddSection("Aim Tracking")
	addSwitch(tab, "Aimbot (Camera)", "Smooth camera tracking within FOV", "aimbotEnabled", function(on)
		setStatus(on and "Aimbot ON" or "Aimbot OFF")
	end, true)
	addSwitch(tab, "Require Right-Click (ADS)", "Only aim while holding RMB", "aimbotHoldRMB")
	addSwitch(tab, "Visibility Check", "Ignore targets behind solid blocks", "aimbotVisCheck")
	addSwitch(tab, "Target Bots (BotRigs)", "Also lock onto enemy AI bots", "aimbotBots")
	rememberControl(tab:AddDropdown("Target Bone", { "Head", "UpperTorso" }, cfg.aimbotPart, function(value)
		changeSetting("aimbotPart", value)
	end, "aimbotPart"), "aimbotPart")
	addSlider(tab, "Aimbot FOV", "aimbotFov", 40, 400, 10, "px")
	addSlider(tab, "Aim Smoothness", "aimbotSmooth", 0.05, 1.0, 0.05, "")
	addSwitch(tab, "Show FOV Circle", "Non-blocking screen FOV ring", "showFov")
	tab:AddSection("Weapons")
	addSwitch(tab, "Silent Aim (Rage)", "Redirects shot packet via VoxelSend", "silentAim", function(on)
		setStatus(on and "Silent Aim ON (use small FOV)" or "Silent Aim OFF")
	end)
	addSwitch(tab, "No Recoil", "Disables GunRecoil camera kick & bloom", "noRecoil", function(on)
		setStatus(on and "No Recoil ON" or "No Recoil OFF")
	end)
	addSwitch(tab, "No Spread", "Zeroes bullet spread cone on fire", "noSpread")
end

local function buildVisualsTab(tab)
	tab:AddSection("Player & Bot Overlays")
	addSwitch(tab, "ESP Chams (Highlight)", "Through-wall silhouette on targets", "espChams", updateEsp, true)
	addSwitch(tab, "ESP Names & Shield", "Name + spawn protection tag", "espNames", updateEsp)
	addSwitch(tab, "ESP Health", "Current HP / MaxHP", "espHealth", updateEsp)
	addSwitch(tab, "ESP Weapon", "Shows equipped gun or tool", "espWeapon", updateEsp)
	addSwitch(tab, "ESP Distance", "Distance in meters", "espDist", updateEsp)
	addSwitch(tab, "Include Bots in ESP", "Highlight enemy BotRigs", "espBots", updateEsp)
	addSwitch(tab, "Enemy Only", "Hide teammates (auto off in GunGame)", "espEnemyOnly", updateEsp)
	tab:AddSection("Environment")
	addSwitch(tab, "No Smoke", "Clears smoke grenade clouds locally", "noSmoke", function(on)
		if on then clearSmokeEffect() end
	end)
	addSwitch(tab, "Fullbright", "Removes darkness & fog (restores on off)", "fullbright", applyFullbright)
end

local function buildMiscTab(tab, doCleanup)
	tab:AddSection("Movement")
	addSwitch(tab, "Custom WalkSpeed", "Overrides Humanoid WalkSpeed", "speedEnabled", applyMovement)
	addSlider(tab, "WalkSpeed", "walkSpeed", 16, 45, 1, "", applyMovement)
	addSwitch(tab, "Custom JumpPower", "Overrides Humanoid JumpPower", "jumpEnabled", applyMovement)
	addSlider(tab, "JumpPower", "jumpPower", 50, 120, 2, "", applyMovement)
	addSwitch(tab, "Infinite Jump", "Jump again mid-air on Space", "infJump")
	tab:AddSection("Session & Hotkeys")
	addSwitch(tab, "Anti-AFK", "Prevents idle disconnect via VirtualUser", "antiAfk")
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
		applyMovement()
		updateEsp()
		setStatus("Defaults restored")
	end)
	tab:AddButton("Unload Script & Restore All", doCleanup)
end

-- Cleanup
local cleanedUp = false
local function cleanupSuite()
	if cleanedUp then return end
	cleanedUp = true
	if wsModified then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = origWS end
	end
	if jpModified then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.JumpPower = origJP end
	end
	applyFullbright(false)
	clearAllEsp()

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
	env._VWSakuraCleanup = nil
end
Hub:OnUnload(cleanupSuite)

local function cleanup()
	Hub:Unload()
end
env._VWSakuraCleanup = cleanup

-- Instantiate Pages
local combatPage = Hub:CreateTab("Combat", "combat")
local visualsPage = Hub:CreateTab("Visuals", "visuals")
local miscPage = Hub:CreateTab("Move & Misc", "settings")

buildCombatTab(combatPage)
buildVisualsTab(visualsPage)
buildMiscTab(miscPage, cleanup)
combatPage:Select()

if cfg.fullbright then applyFullbright(true) end
applyMovement()
updateEsp()

-- UI Actions
track(LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.3)
	wsModified = false
	jpModified = false
	applyMovement()
end))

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
			clearAllEsp()
		else
			if not panicMinimized then Hub:SetVisible(true) end
			updateEsp()
		end
	elseif name == cfg.menuKey and cfg.menuKey ~= "None" and not panicHidden then
		Hub:Toggle()
		if not Hub.Visible then Hub.MiniPill.Visible = false end
	end
end))

-- Main Render Loop
local espAccum = 0
track(RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera

	if (cfg.aimbotEnabled or cfg.silentAim) and cfg.showFov and not panicHidden then
		local d = cfg.aimbotFov * 2
		FovCircle.Size = UDim2.fromOffset(d, d)
		FovCircle.Visible = true
	else
		FovCircle.Visible = false
	end

	if cfg.aimbotEnabled and cam and not UserInputService:GetFocusedTextBox() then
		local aiming = (not cfg.aimbotHoldRMB) or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		if aiming then
			local part = findBestAimTarget(cfg.aimbotBots, cfg.aimbotVisCheck, cfg.aimbotFov)
			if part then
				local targetCF = CFrame.lookAt(cam.CFrame.Position, part.Position)
				local alpha = math.clamp(cfg.aimbotSmooth * math.min(dt * 60, 2), 0.02, 1)
				cam.CFrame = cam.CFrame:Lerp(targetCF, alpha)
			end
		end
	end

	if cfg.noSmoke then
		clearSmokeEffect()
	end

	if cfg.fullbright then
		Lighting.ClockTime = 14
		Lighting.Brightness = 2.5
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 100000
	end

	applyMovement()

	espAccum = espAccum + dt
	if espAccum >= 0.1 then
		espAccum = 0
		updateEsp()
	end
end))

print(string.format("[VWSakura] Ready | gui=%s | recoilHook=%s | voxelSendHook=%s",
	ScreenGui:GetFullName(), tostring(type(GunRecoilMod) == "table"), tostring(type(shared.VoxelSend) == "function")))

return { Unload = cleanup, Destroy = cleanup }
