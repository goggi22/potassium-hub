-- Voxel Wars — Sakura Material You (MD3) Script
-- PlaceId: 78884249003161 | GameId: 10773416193

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env._VWSakuraCleanup) == "function" then
	pcall(env._VWSakuraCleanup)
end

-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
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
local minimized = false
local activeRebind = nil
local ScreenGui, Window, MiniPill, FovCircle, espFolder
local uiRefreshers = {}

-- Material Icons (OpenType ligatures)
local ICON_URL = "https://raw.githubusercontent.com/google/material-design-icons/master/font/MaterialIcons-Regular.ttf"
local ASSET_DIR = "sakura_assets"
local TTF_PATH = ASSET_DIR .. "/MaterialIcons-Regular.ttf"
local JSON_PATH = ASSET_DIR .. "/MaterialIcons-Regular.json"

local iconFontFace, iconFontLoaded = nil, false
pcall(function()
	if type(getcustomasset) ~= "function" or type(writefile) ~= "function" then return end
	if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(ASSET_DIR) then
		makefolder(ASSET_DIR)
	end
	local hasTtf = type(isfile) == "function" and isfile(TTF_PATH)
	if not hasTtf and type(game.HttpGet) == "function" then
		local data = game:HttpGet(ICON_URL)
		if type(data) == "string" and #data > 50000 then
			writefile(TTF_PATH, data)
			hasTtf = true
		end
	end
	if hasTtf then
		writefile(JSON_PATH, HttpService:JSONEncode({
			name = "MaterialIcons",
			faces = { { name = "Regular", weight = 400, style = "normal", assetId = getcustomasset(TTF_PATH) } },
		}))
		iconFontFace = Font.new(getcustomasset(JSON_PATH))
		iconFontLoaded = true
	end
end)

local FONT_SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
local FONT_BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
local FONT_MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)

-- Sakura Rose M3 Tonal Palette
local M3 = {
	surface = Color3.fromRGB(36, 25, 31),
	surfaceLow = Color3.fromRGB(45, 31, 38),
	surfaceContainer = Color3.fromRGB(54, 38, 46),
	surfaceHigh = Color3.fromRGB(66, 47, 57),
	onSurface = Color3.fromRGB(246, 232, 238),
	onSurfaceVar = Color3.fromRGB(205, 174, 187),
	primary = Color3.fromRGB(244, 167, 196),
	onPrimary = Color3.fromRGB(64, 24, 42),
	primaryCont = Color3.fromRGB(108, 49, 76),
	onPrimaryCont = Color3.fromRGB(252, 222, 234),
	secCont = Color3.fromRGB(88, 52, 69),
	onSecCont = Color3.fromRGB(249, 226, 236),
	outline = Color3.fromRGB(132, 98, 113),
	danger = Color3.fromRGB(242, 140, 155),
	ally = Color3.fromRGB(145, 220, 185),
	botCol = Color3.fromRGB(255, 196, 130),
}

local function tween(obj, props, dur)
	local tw = TweenService:Create(obj, TweenInfo.new(dur or 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function makeCorner(parent, px)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
	return c
end

local function makePad(parent, l, r, t, b)
	local u = Instance.new("UIPadding")
	u.PaddingLeft = UDim.new(0, l)
	u.PaddingRight = UDim.new(0, r)
	u.PaddingTop = UDim.new(0, t)
	u.PaddingBottom = UDim.new(0, b)
	u.Parent = parent
	return u
end

local function makeText(parent, txt, size, face, col, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = txt
	l.TextSize = size
	l.FontFace = face or FONT_SANS
	l.TextColor3 = col or M3.onSurface
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function makeIcon(parent, ligature, sizePx, col, fallback)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromOffset(sizePx + 4, sizePx + 4)
	l.TextSize = sizePx
	l.TextColor3 = col or M3.onSurface
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	if iconFontLoaded and iconFontFace then
		l.FontFace = iconFontFace
		l.Text = ligature
	else
		l.FontFace = FONT_BOLD
		l.Text = fallback or string.upper(string.sub(ligature, 1, 1))
	end
	l.Parent = parent
	return l
end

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
-- SAKURA MATERIAL YOU UI
-- ============================================================================

local guiParent = CoreGui
if type(gethui) == "function" then
	local ok, h = pcall(gethui)
	if ok and h then guiParent = h end
elseif LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui") then
	guiParent = LocalPlayer.PlayerGui
end

ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "VoxelWarsSakuraMD3"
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
makeCorner(FovCircle, 999)
local fovStroke = Instance.new("UIStroke")
fovStroke.Color = M3.primary
fovStroke.Transparency = 0.45
fovStroke.Thickness = 1.5
fovStroke.Parent = FovCircle

Window = Instance.new("Frame")
Window.Name = "Window"
Window.AnchorPoint = Vector2.new(0.5, 0.5)
Window.Position = UDim2.fromScale(0.5, 0.5)
Window.Size = UDim2.fromOffset(475, 450)
Window.BackgroundColor3 = M3.surface
Window.BorderSizePixel = 0
Window.Parent = ScreenGui
makeCorner(Window, 24)
makePad(Window, 14, 14, 14, 14)

local winStroke = Instance.new("UIStroke")
winStroke.Color = M3.surfaceHigh
winStroke.Thickness = 1
winStroke.Parent = Window

local uiScale = Instance.new("UIScale")
uiScale.Scale = 1
uiScale.Parent = Window

local function updateAdaptiveScale()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	uiScale.Scale = math.clamp(math.min(vp.X / 1100, vp.Y / 720), 0.78, 1.15)
end
updateAdaptiveScale()

local winLayout = Instance.new("UIListLayout")
winLayout.SortOrder = Enum.SortOrder.LayoutOrder
winLayout.Padding = UDim.new(0, 10)
winLayout.Parent = Window

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 40)
Header.BackgroundTransparency = 1
Header.LayoutOrder = 1
Header.Parent = Window

local Avatar = Instance.new("Frame")
Avatar.Size = UDim2.fromOffset(36, 36)
Avatar.BackgroundColor3 = M3.primaryCont
Avatar.BorderSizePixel = 0
Avatar.Parent = Header
makeCorner(Avatar, 12)
local avIco = makeIcon(Avatar, "military_tech", 18, M3.onPrimaryCont, "V")
avIco.AnchorPoint = Vector2.new(0.5, 0.5)
avIco.Position = UDim2.fromScale(0.5, 0.5)

local titleLbl = makeText(Header, "Voxel Wars", 15, FONT_BOLD, M3.onSurface)
titleLbl.Size = UDim2.new(1, -135, 0, 18)
titleLbl.Position = UDim2.fromOffset(46, 2)

local subLbl = makeText(Header, "Sakura MD3 · Combat & Visuals", 11, FONT_SANS, M3.onSurfaceVar)
subLbl.Size = UDim2.new(1, -135, 0, 14)
subLbl.Position = UDim2.fromOffset(46, 21)

local function makeHeaderBtn(xOff, iconName, fb, bgCol, fgCol)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(28, 28)
	b.Position = UDim2.new(1, xOff, 0, 4)
	b.BackgroundColor3 = bgCol
	b.Text = ""
	b.AutoButtonColor = false
	b.Parent = Header
	makeCorner(b, 999)
	local ic = makeIcon(b, iconName, 15, fgCol, fb)
	ic.AnchorPoint = Vector2.new(0.5, 0.5)
	ic.Position = UDim2.fromScale(0.5, 0.5)
	return b
end

local MinBtn = makeHeaderBtn(-64, "remove", "-", M3.surfaceContainer, M3.onSurfaceVar)
local CloseBtn = makeHeaderBtn(-28, "close", "X", M3.surfaceContainer, M3.danger)

MiniPill = Instance.new("TextButton")
MiniPill.Name = "MiniPill"
MiniPill.AnchorPoint = Vector2.new(0.5, 0.5)
MiniPill.Position = UDim2.fromOffset(110, 80)
MiniPill.Size = UDim2.fromOffset(156, 34)
MiniPill.BackgroundColor3 = M3.surface
MiniPill.Text = ""
MiniPill.AutoButtonColor = false
MiniPill.Visible = false
MiniPill.Parent = ScreenGui
makeCorner(MiniPill, 999)
local miniStroke = Instance.new("UIStroke")
miniStroke.Color = M3.primary
miniStroke.Thickness = 1
miniStroke.Parent = MiniPill
local miniIco = makeIcon(MiniPill, "military_tech", 15, M3.primary, "V")
miniIco.Position = UDim2.fromOffset(10, 7)
local miniTxt = makeText(MiniPill, "Voxel Wars", 12, FONT_BOLD, M3.onSurface)
miniTxt.Size = UDim2.new(1, -38, 1, 0)
miniTxt.Position = UDim2.fromOffset(32, 0)

local function makeDraggable(handle, target)
	local dragging, dragStart, startPos = false, nil, nil
	track(handle.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = inp.Position
			startPos = target.Position
		end
	end))
	track(UserInputService.InputChanged:Connect(function(inp)
		if not dragging then return end
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			local delta = inp.Position - dragStart
			local cam = workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
			local absSize = target.AbsoluteSize
			local baseX = startPos.X.Scale * vp.X + startPos.X.Offset + delta.X
			local baseY = startPos.Y.Scale * vp.Y + startPos.Y.Offset + delta.Y
			local halfW = absSize.X * target.AnchorPoint.X
			local halfH = absSize.Y * target.AnchorPoint.Y
			target.Position = UDim2.fromOffset(
				math.clamp(baseX, halfW + 6, math.max(halfW + 6, vp.X - absSize.X + halfW - 6)),
				math.clamp(baseY, halfH + 6, math.max(halfH + 6, vp.Y - absSize.Y + halfH - 6))
			)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end
makeDraggable(Header, Window)
makeDraggable(MiniPill, MiniPill)

local NavBar = Instance.new("Frame")
NavBar.Size = UDim2.new(1, 0, 0, 36)
NavBar.BackgroundColor3 = M3.surfaceLow
NavBar.BorderSizePixel = 0
NavBar.LayoutOrder = 2
NavBar.Parent = Window
makeCorner(NavBar, 999)
makePad(NavBar, 4, 4, 4, 4)

local navLay = Instance.new("UIListLayout")
navLay.FillDirection = Enum.FillDirection.Horizontal
navLay.SortOrder = Enum.SortOrder.LayoutOrder
navLay.Padding = UDim.new(0, 4)
navLay.Parent = NavBar

local PageHost = Instance.new("Frame")
PageHost.Size = UDim2.new(1, 0, 1, -124)
PageHost.BackgroundTransparency = 1
PageHost.ClipsDescendants = true
PageHost.LayoutOrder = 3
PageHost.Parent = Window

local Snackbar = Instance.new("Frame")
Snackbar.Size = UDim2.new(1, 0, 0, 28)
Snackbar.BackgroundColor3 = M3.surfaceLow
Snackbar.BorderSizePixel = 0
Snackbar.LayoutOrder = 4
Snackbar.Parent = Window
makeCorner(Snackbar, 12)
makePad(Snackbar, 10, 10, 0, 0)

local snackLbl = makeText(Snackbar, "Ready · Config auto-saved", 11, FONT_SANS, M3.onSurfaceVar)
snackLbl.Size = UDim2.new(1, -70, 1, 0)

local ResetBtn = Instance.new("TextButton")
ResetBtn.Size = UDim2.fromOffset(64, 20)
ResetBtn.Position = UDim2.new(1, -64, 0.5, -10)
ResetBtn.BackgroundColor3 = M3.primaryCont
ResetBtn.Text = "Reset"
ResetBtn.TextSize = 11
ResetBtn.FontFace = FONT_BOLD
ResetBtn.TextColor3 = M3.onPrimaryCont
ResetBtn.AutoButtonColor = false
ResetBtn.Parent = Snackbar
makeCorner(ResetBtn, 999)

local function setStatus(msg)
	snackLbl.Text = msg
end

-- Tabs & Control Builders
local pages, navBtns = {}, {}

local function selectTab(tabKey)
	for k, page in pairs(pages) do
		page.Visible = (k == tabKey)
	end
	for k, info in pairs(navBtns) do
		local on = (k == tabKey)
		tween(info.btn, { BackgroundColor3 = on and M3.secCont or M3.surfaceLow }, 0.16)
		tween(info.lbl, { TextColor3 = on and M3.onSecCont or M3.onSurfaceVar }, 0.16)
		tween(info.ico, { TextColor3 = on and M3.onSecCont or M3.onSurfaceVar }, 0.16)
	end
end

local function createTabPage(key, label, iconName, order)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1 / 3, -3, 1, 0)
	btn.BackgroundColor3 = M3.surfaceLow
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.LayoutOrder = order
	btn.Parent = NavBar
	makeCorner(btn, 999)

	local inner = Instance.new("Frame")
	inner.Size = UDim2.fromScale(1, 1)
	inner.BackgroundTransparency = 1
	inner.Parent = btn
	local il = Instance.new("UIListLayout")
	il.FillDirection = Enum.FillDirection.Horizontal
	il.HorizontalAlignment = Enum.HorizontalAlignment.Center
	il.VerticalAlignment = Enum.VerticalAlignment.Center
	il.Padding = UDim.new(0, 5)
	il.Parent = inner

	local ico = makeIcon(inner, iconName, 14, M3.onSurfaceVar)
	local lbl = makeText(inner, label, 12, FONT_BOLD, M3.onSurfaceVar)
	lbl.Size = UDim2.fromOffset(0, 16)
	lbl.AutomaticSize = Enum.AutomaticSize.X

	navBtns[key] = { btn = btn, lbl = lbl, ico = ico }

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 3
	scroll.ScrollBarImageColor3 = M3.outline
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Visible = false
	scroll.Parent = PageHost

	local lay = Instance.new("UIListLayout")
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0, 8)
	lay.Parent = scroll
	makePad(scroll, 2, 6, 2, 4)

	pages[key] = scroll
	track(btn.Activated:Connect(function()
		selectTab(key)
	end))
	return scroll
end

local function addSwitch(parent, titleTxt, subTxt, cfgKey, order, onChanged)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 52)
	card.BackgroundColor3 = M3.surfaceContainer
	card.BorderSizePixel = 0
	card.LayoutOrder = order
	card.Parent = parent
	makeCorner(card, 16)
	makePad(card, 12, 12, 8, 8)

	local tLbl = makeText(card, titleTxt, 13, FONT_BOLD, M3.onSurface)
	tLbl.Size = UDim2.new(1, -64, 0, 18)

	local sLbl = makeText(card, subTxt, 11, FONT_SANS, M3.onSurfaceVar)
	sLbl.Size = UDim2.new(1, -64, 0, 14)
	sLbl.Position = UDim2.fromOffset(0, 20)

	local swTrack = Instance.new("TextButton")
	swTrack.Size = UDim2.fromOffset(48, 28)
	swTrack.Position = UDim2.new(1, -48, 0.5, -14)
	swTrack.Text = ""
	swTrack.AutoButtonColor = false
	swTrack.Parent = card
	makeCorner(swTrack, 999)

	local swStroke = Instance.new("UIStroke")
	swStroke.Thickness = 1.5
	swStroke.Parent = swTrack

	local thumb = Instance.new("Frame")
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	thumb.BorderSizePixel = 0
	thumb.Parent = swTrack
	makeCorner(thumb, 999)

	local checkIco = makeIcon(thumb, "check", 13, M3.primaryCont, "v")
	checkIco.AnchorPoint = Vector2.new(0.5, 0.5)
	checkIco.Position = UDim2.fromScale(0.5, 0.5)

	local function refresh(instant)
		local on = cfg[cfgKey] == true
		local dur = instant and 0 or 0.16
		tween(swTrack, { BackgroundColor3 = on and M3.primary or M3.surfaceHigh }, dur)
		tween(swStroke, { Color = on and M3.primary or M3.outline }, dur)
		tween(thumb, {
			Size = on and UDim2.fromOffset(20, 20) or UDim2.fromOffset(14, 14),
			Position = on and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 14, 0.5, 0),
			BackgroundColor3 = on and M3.onPrimary or M3.outline,
		}, dur)
		checkIco.Visible = on
	end

	refresh(true)
	table.insert(uiRefreshers, function()
		refresh(true)
		if onChanged then onChanged(cfg[cfgKey]) end
	end)

	track(swTrack.Activated:Connect(function()
		cfg[cfgKey] = not cfg[cfgKey]
		refresh(false)
		saveCfg()
		if onChanged then onChanged(cfg[cfgKey]) end
	end))
end

local function addSlider(parent, titleTxt, cfgKey, minVal, maxVal, stepVal, suffix, order, onChanged)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 58)
	card.BackgroundColor3 = M3.surfaceContainer
	card.BorderSizePixel = 0
	card.LayoutOrder = order
	card.Parent = parent
	makeCorner(card, 16)
	makePad(card, 12, 12, 8, 8)

	local tLbl = makeText(card, titleTxt, 13, FONT_BOLD, M3.onSurface)
	tLbl.Size = UDim2.new(1, -74, 0, 18)

	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromOffset(62, 20)
	pill.Position = UDim2.new(1, -62, 0, -1)
	pill.BackgroundColor3 = M3.primaryCont
	pill.BorderSizePixel = 0
	pill.Parent = card
	makeCorner(pill, 999)

	local valLbl = makeText(pill, "", 11, FONT_MONO, M3.onPrimaryCont, Enum.TextXAlignment.Center)
	valLbl.Size = UDim2.fromScale(1, 1)

	local barTrack = Instance.new("Frame")
	barTrack.Size = UDim2.new(1, 0, 0, 10)
	barTrack.Position = UDim2.new(0, 0, 1, -12)
	barTrack.BackgroundColor3 = M3.surfaceHigh
	barTrack.BorderSizePixel = 0
	barTrack.Parent = card
	makeCorner(barTrack, 999)

	local fillBar = Instance.new("Frame")
	fillBar.Size = UDim2.fromScale(0.5, 1)
	fillBar.BackgroundColor3 = M3.primary
	fillBar.BorderSizePixel = 0
	fillBar.Parent = barTrack
	makeCorner(fillBar, 999)

	local thumbBar = Instance.new("Frame")
	thumbBar.AnchorPoint = Vector2.new(0.5, 0.5)
	thumbBar.Size = UDim2.fromOffset(4, 22)
	thumbBar.Position = UDim2.fromScale(0.5, 0.5)
	thumbBar.BackgroundColor3 = M3.primary
	thumbBar.BorderSizePixel = 0
	thumbBar.Parent = barTrack
	makeCorner(thumbBar, 999)
	local cut = Instance.new("UIStroke")
	cut.Color = M3.surfaceContainer
	cut.Thickness = 2.5
	cut.Parent = thumbBar

	local hitBtn = Instance.new("TextButton")
	hitBtn.Size = UDim2.new(1, 0, 0, 26)
	hitBtn.Position = UDim2.new(0, 0, 1, -20)
	hitBtn.BackgroundTransparency = 1
	hitBtn.Text = ""
	hitBtn.Parent = card

	local function fmtVal(v)
		if stepVal >= 1 then
			return string.format("%d%s", math.round(v), suffix)
		elseif stepVal >= 0.1 then
			return string.format("%.1f%s", v, suffix)
		end
		return string.format("%.2f%s", v, suffix)
	end

	local function refresh()
		local v = math.clamp(tonumber(cfg[cfgKey]) or minVal, minVal, maxVal)
		local alpha = (v - minVal) / math.max(maxVal - minVal, 1e-6)
		fillBar.Size = UDim2.fromScale(alpha, 1)
		thumbBar.Position = UDim2.fromScale(alpha, 0.5)
		valLbl.Text = fmtVal(v)
	end

	local function updateFromX(absX)
		local pos = barTrack.AbsolutePosition.X
		local wid = math.max(barTrack.AbsoluteSize.X, 1)
		local alpha = math.clamp((absX - pos) / wid, 0, 1)
		local raw = minVal + (maxVal - minVal) * alpha
		local snapped = math.clamp(math.round(raw / stepVal) * stepVal, minVal, maxVal)
		snapped = math.round(snapped * 1000) / 1000
		if cfg[cfgKey] ~= snapped then
			cfg[cfgKey] = snapped
			refresh()
			if onChanged then onChanged(snapped) end
		end
	end

	local sliding = false
	track(hitBtn.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			updateFromX(inp.Position.X)
		end
	end))
	track(UserInputService.InputChanged:Connect(function(inp)
		if sliding and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
			updateFromX(inp.Position.X)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(inp)
		if sliding and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
			sliding = false
			saveCfg()
		end
	end))

	refresh()
	table.insert(uiRefreshers, function()
		refresh()
		if onChanged then onChanged(cfg[cfgKey]) end
	end)
end

local function addKeybindRow(parent, titleTxt, cfgKey, order)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 44)
	card.BackgroundColor3 = M3.surfaceContainer
	card.BorderSizePixel = 0
	card.LayoutOrder = order
	card.Parent = parent
	makeCorner(card, 16)
	makePad(card, 12, 12, 8, 8)

	local tLbl = makeText(card, titleTxt, 13, FONT_BOLD, M3.onSurface)
	tLbl.Size = UDim2.new(1, -110, 1, 0)

	local bindBtn = Instance.new("TextButton")
	bindBtn.Size = UDim2.fromOffset(96, 26)
	bindBtn.Position = UDim2.new(1, -96, 0.5, -13)
	bindBtn.BackgroundColor3 = M3.secCont
	bindBtn.TextColor3 = M3.onSecCont
	bindBtn.TextSize = 11
	bindBtn.FontFace = FONT_MONO
	bindBtn.AutoButtonColor = false
	bindBtn.Text = cfg[cfgKey]
	bindBtn.Parent = card
	makeCorner(bindBtn, 999)

	table.insert(uiRefreshers, function()
		bindBtn.Text = cfg[cfgKey]
	end)

	track(bindBtn.Activated:Connect(function()
		activeRebind = { key = cfgKey, btn = bindBtn }
		bindBtn.Text = "Press key..."
		bindBtn.BackgroundColor3 = M3.primaryCont
	end))
end

local function addCycleRow(parent, titleTxt, cfgKey, options, order)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 44)
	card.BackgroundColor3 = M3.surfaceContainer
	card.BorderSizePixel = 0
	card.LayoutOrder = order
	card.Parent = parent
	makeCorner(card, 16)
	makePad(card, 12, 12, 8, 8)

	local tLbl = makeText(card, titleTxt, 13, FONT_BOLD, M3.onSurface)
	tLbl.Size = UDim2.new(1, -110, 1, 0)

	local cycBtn = Instance.new("TextButton")
	cycBtn.Size = UDim2.fromOffset(96, 26)
	cycBtn.Position = UDim2.new(1, -96, 0.5, -13)
	cycBtn.BackgroundColor3 = M3.primaryCont
	cycBtn.TextColor3 = M3.onPrimaryCont
	cycBtn.TextSize = 11
	cycBtn.FontFace = FONT_BOLD
	cycBtn.AutoButtonColor = false
	cycBtn.Text = tostring(cfg[cfgKey])
	cycBtn.Parent = card
	makeCorner(cycBtn, 999)

	table.insert(uiRefreshers, function()
		cycBtn.Text = tostring(cfg[cfgKey])
	end)

	track(cycBtn.Activated:Connect(function()
		local idx = table.find(options, cfg[cfgKey]) or 1
		local nextIdx = (idx % #options) + 1
		cfg[cfgKey] = options[nextIdx]
		cycBtn.Text = cfg[cfgKey]
		saveCfg()
	end))
end

-- Tab Builders
local function buildCombatTab(tabPage)
	addSwitch(tabPage, "Aimbot (Camera)", "Smooth camera tracking within FOV", "aimbotEnabled", 1, function(on)
		setStatus(on and "Aimbot ON" or "Aimbot OFF")
	end)
	addSwitch(tabPage, "Require Right-Click (ADS)", "Only aim while holding RMB", "aimbotHoldRMB", 2)
	addSwitch(tabPage, "Visibility Check", "Ignore targets behind solid blocks", "aimbotVisCheck", 3)
	addSwitch(tabPage, "Target Bots (BotRigs)", "Also lock onto enemy AI bots", "aimbotBots", 4)
	addCycleRow(tabPage, "Target Bone", "aimbotPart", { "Head", "UpperTorso" }, 5)
	addSlider(tabPage, "Aimbot FOV", "aimbotFov", 40, 400, 10, "px", 6)
	addSlider(tabPage, "Aim Smoothness", "aimbotSmooth", 0.05, 1.0, 0.05, "", 7)
	addSwitch(tabPage, "Show FOV Circle", "Non-blocking screen FOV ring", "showFov", 8)
	addSwitch(tabPage, "Silent Aim (Rage)", "Redirects shot packet via VoxelSend", "silentAim", 9, function(on)
		setStatus(on and "Silent Aim ON (use small FOV)" or "Silent Aim OFF")
	end)
	addSwitch(tabPage, "No Recoil", "Disables GunRecoil camera kick & bloom", "noRecoil", 10, function(on)
		setStatus(on and "No Recoil ON" or "No Recoil OFF")
	end)
	addSwitch(tabPage, "No Spread", "Zeroes bullet spread cone on fire", "noSpread", 11)
end

local function buildVisualsTab(tabPage)
	addSwitch(tabPage, "ESP Chams (Highlight)", "Through-wall silhouette on targets", "espChams", 1, updateEsp)
	addSwitch(tabPage, "ESP Names & Shield", "Name + spawn protection tag", "espNames", 2, updateEsp)
	addSwitch(tabPage, "ESP Health", "Current HP / MaxHP", "espHealth", 3, updateEsp)
	addSwitch(tabPage, "ESP Weapon", "Shows equipped gun or tool", "espWeapon", 4, updateEsp)
	addSwitch(tabPage, "ESP Distance", "Distance in meters", "espDist", 5, updateEsp)
	addSwitch(tabPage, "Include Bots in ESP", "Highlight enemy BotRigs", "espBots", 6, updateEsp)
	addSwitch(tabPage, "Enemy Only", "Hide teammates (auto off in GunGame)", "espEnemyOnly", 7, updateEsp)
	addSwitch(tabPage, "No Smoke", "Clears smoke grenade clouds locally", "noSmoke", 8, function(on)
		if on then clearSmokeEffect() end
	end)
	addSwitch(tabPage, "Fullbright", "Removes darkness & fog (restores on off)", "fullbright", 9, applyFullbright)
end

local function buildMiscTab(tabPage, doCleanup)
	addSwitch(tabPage, "Custom WalkSpeed", "Overrides Humanoid WalkSpeed", "speedEnabled", 1, applyMovement)
	addSlider(tabPage, "WalkSpeed", "walkSpeed", 16, 45, 1, "", 2, applyMovement)
	addSwitch(tabPage, "Custom JumpPower", "Overrides Humanoid JumpPower", "jumpEnabled", 3, applyMovement)
	addSlider(tabPage, "JumpPower", "jumpPower", 50, 120, 2, "", 4, applyMovement)
	addSwitch(tabPage, "Infinite Jump", "Jump again mid-air on Space", "infJump", 5)
	addSwitch(tabPage, "Anti-AFK", "Prevents idle disconnect via VirtualUser", "antiAfk", 6)
	addKeybindRow(tabPage, "Menu Toggle Key", "menuKey", 7)
	addKeybindRow(tabPage, "Panic Hide Key", "panicKey", 8)

	local unloadCard = Instance.new("Frame")
	unloadCard.Size = UDim2.new(1, 0, 0, 44)
	unloadCard.BackgroundColor3 = M3.surfaceContainer
	unloadCard.BorderSizePixel = 0
	unloadCard.LayoutOrder = 9
	unloadCard.Parent = tabPage
	makeCorner(unloadCard, 16)
	makePad(unloadCard, 12, 12, 8, 8)
	local uLbl = makeText(unloadCard, "Unload Script & Restore All", 13, FONT_BOLD, M3.danger)
	uLbl.Size = UDim2.new(1, -100, 1, 0)
	local uBtn = Instance.new("TextButton")
	uBtn.Size = UDim2.fromOffset(88, 26)
	uBtn.Position = UDim2.new(1, -88, 0.5, -13)
	uBtn.BackgroundColor3 = M3.primaryCont
	uBtn.TextColor3 = M3.danger
	uBtn.Text = "Unload"
	uBtn.TextSize = 11
	uBtn.FontFace = FONT_BOLD
	uBtn.AutoButtonColor = false
	uBtn.Parent = unloadCard
	makeCorner(uBtn, 999)
	track(uBtn.Activated:Connect(doCleanup))
end

-- Cleanup
local function cleanup()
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
env._VWSakuraCleanup = cleanup

-- Instantiate Pages
local combatPage = createTabPage("combat", "Combat", "gps_fixed", 1)
local visualsPage = createTabPage("visuals", "Visuals", "visibility", 2)
local miscPage = createTabPage("misc", "Move & Misc", "tune", 3)

buildCombatTab(combatPage)
buildVisualsTab(visualsPage)
buildMiscTab(miscPage, cleanup)
selectTab("combat")

if cfg.fullbright then applyFullbright(true) end
applyMovement()
updateEsp()

-- UI Actions
track(CloseBtn.Activated:Connect(cleanup))
track(MinBtn.Activated:Connect(function()
	minimized = true
	Window.Visible = false
	MiniPill.Visible = not panicHidden
end))
track(MiniPill.Activated:Connect(function()
	minimized = false
	MiniPill.Visible = false
	Window.Visible = not panicHidden
end))
track(ResetBtn.Activated:Connect(function()
	local defs = defaultCfg()
	for k, v in pairs(defs) do cfg[k] = v end
	saveCfg()
	for _, fn in ipairs(uiRefreshers) do pcall(fn) end
	applyFullbright(cfg.fullbright)
	applyMovement()
	updateEsp()
	setStatus("Defaults restored")
end))

track(LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.3)
	wsModified = false
	jpModified = false
	applyMovement()
end))

track(UserInputService.InputBegan:Connect(function(inp, gpe)
	if activeRebind then
		if inp.UserInputType == Enum.UserInputType.Keyboard then
			local kName = inp.KeyCode == Enum.KeyCode.Escape and "None" or inp.KeyCode.Name
			cfg[activeRebind.key] = kName
			activeRebind.btn.Text = kName
			activeRebind.btn.BackgroundColor3 = M3.secCont
			activeRebind = nil
			saveCfg()
			setStatus("Keybind updated: " .. kName)
		end
		return
	end

	if gpe or UserInputService:GetFocusedTextBox() then return end
	if inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local name = inp.KeyCode.Name

	if name == cfg.panicKey and cfg.panicKey ~= "None" then
		panicHidden = not panicHidden
		if panicHidden then
			Window.Visible = false
			MiniPill.Visible = false
			FovCircle.Visible = false
			clearAllEsp()
		else
			Window.Visible = not minimized
			MiniPill.Visible = minimized
			updateEsp()
		end
	elseif name == cfg.menuKey and cfg.menuKey ~= "None" and not panicHidden then
		if minimized then
			minimized = false
			MiniPill.Visible = false
			Window.Visible = true
		else
			Window.Visible = not Window.Visible
		end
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

if workspace.CurrentCamera then
	track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateAdaptiveScale))
end

print(string.format("[VWSakura] Ready | gui=%s | recoilHook=%s | voxelSendHook=%s",
	ScreenGui:GetFullName(), tostring(type(GunRecoilMod) == "table"), tostring(type(shared.VoxelSend) == "function")))

return { Unload = cleanup, Destroy = cleanup }
