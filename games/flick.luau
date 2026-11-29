-- [FPS] Flick — Sakura Material You (MD3) Script
-- PlaceId: 136801880565837 | GameId: 8795154789

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env._FlickSakuraCleanup) == "function" then
	pcall(env._FlickSakuraCleanup)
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
local minimized = false
local activeRebind = nil
local ScreenGui, Window, MiniPill, FovCircle, overlayFolder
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
ScreenGui.Name = "FlickSuiteMD3"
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
Window.Size = UDim2.fromOffset(470, 440)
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
local avIco = makeIcon(Avatar, "bolt", 18, M3.onPrimaryCont, "F")
avIco.AnchorPoint = Vector2.new(0.5, 0.5)
avIco.Position = UDim2.fromScale(0.5, 0.5)

local titleLbl = makeText(Header, "Flick Suite", 15, FONT_BOLD, M3.onSurface)
titleLbl.Size = UDim2.new(1, -135, 0, 18)
titleLbl.Position = UDim2.fromOffset(46, 2)

local subLbl = makeText(Header, "Sakura MD3 · Aim & Visuals", 11, FONT_SANS, M3.onSurfaceVar)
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
MiniPill.Size = UDim2.fromOffset(146, 34)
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
local miniIco = makeIcon(MiniPill, "bolt", 15, M3.primary, "F")
miniIco.Position = UDim2.fromOffset(10, 7)
local miniTxt = makeText(MiniPill, "Flick Suite", 12, FONT_BOLD, M3.onSurface)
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
	addSwitch(tabPage, "Aim Assist (Camera)", "Smooth camera tracking in FOV", "aimEnabled", 1, function(on)
		setStatus(on and "Aim Assist ON" or "Aim Assist OFF")
	end)
	addSwitch(tabPage, "Require Right-Click (ADS)", "Active only while holding RMB", "aimHoldRMB", 2)
	addSwitch(tabPage, "Visibility Check", "Ignore targets behind map walls", "aimVisCheck", 3)
	addSwitch(tabPage, "Include Bots", "Target workspace.Bots models too", "aimBots", 4)
	addCycleRow(tabPage, "Target Zone", "aimBone", { "Upper", "Center" }, 5)
	addSlider(tabPage, "Aim FOV", "aimFov", 40, 380, 10, "px", 6)
	addSlider(tabPage, "Smoothness", "aimSmooth", 0.05, 1.0, 0.05, "", 7)
	addSwitch(tabPage, "Show FOV Circle", "Non-blocking screen ring", "showFov", 8)
	addSwitch(tabPage, "No Recoil", "Disables CameraHandler kick impulse", "noRecoil", 9, function(on)
		setStatus(on and "No Recoil ON" or "No Recoil OFF")
	end)
end

local function buildVisualsTab(tabPage)
	addSwitch(tabPage, "Chams (Highlight)", "Through-wall silhouette on fighters", "espChams", 1, updateOverlays)
	addSwitch(tabPage, "Show Names", "Display name above target", "espNames", 2, updateOverlays)
	addSwitch(tabPage, "Show Health", "Current HP / MaxHP", "espHealth", 3, updateOverlays)
	addSwitch(tabPage, "Show Weapon", "Displays equipped gun or melee", "espWeapon", 4, updateOverlays)
	addSwitch(tabPage, "Show Distance", "Distance in meters", "espDist", 5, updateOverlays)
	addSwitch(tabPage, "Include Bots", "Highlight workspace.Bots too", "espBots", 6, updateOverlays)
	addSwitch(tabPage, "Fullbright", "Removes darkness & fog (restores on off)", "fullbright", 7, applyFullbright)
end

local function buildMiscTab(tabPage, doCleanup)
	addSwitch(tabPage, "Anti-AFK", "Prevents idle kick via VirtualUser", "antiAfk", 1)
	addKeybindRow(tabPage, "Menu Toggle Key", "menuKey", 2)
	addKeybindRow(tabPage, "Panic Hide Key", "panicKey", 3)

	local unloadCard = Instance.new("Frame")
	unloadCard.Size = UDim2.new(1, 0, 0, 44)
	unloadCard.BackgroundColor3 = M3.surfaceContainer
	unloadCard.BorderSizePixel = 0
	unloadCard.LayoutOrder = 4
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
env._FlickSakuraCleanup = cleanup

-- Instantiate Tabs
local combatPage = createTabPage("combat", "Combat", "gps_fixed", 1)
local visualsPage = createTabPage("visuals", "Visuals", "visibility", 2)
local miscPage = createTabPage("misc", "Settings", "tune", 3)

buildCombatTab(combatPage)
buildVisualsTab(visualsPage)
buildMiscTab(miscPage, cleanup)
selectTab("combat")

if cfg.fullbright then applyFullbright(true) end
updateOverlays()

-- Controls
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
	updateOverlays()
	setStatus("Defaults restored")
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
			clearAllOverlays()
		else
			Window.Visible = not minimized
			MiniPill.Visible = minimized
			updateOverlays()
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

if workspace.CurrentCamera then
	track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateAdaptiveScale))
end

print(string.format("[FlickSuite] Ready | gui=%s | recoilHook=%s",
	ScreenGui:GetFullName(), tostring(type(CameraHandlerMod) == "table")))

return { Unload = cleanup, Destroy = cleanup }
