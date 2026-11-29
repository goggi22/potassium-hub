--[[
    ══════════════════════════════════════════════════════════════════════
    SAKURA ROSE × MATERIAL DESIGN 3 (MD3) UI FRAMEWORK FOR LUAU
    ══════════════════════════════════════════════════════════════════════
    Visual Aesthetics:
      • Sakura Rose M3 Tonal Palette (Hue 345): Stepped tonal surfaces
        (surface -> surfaceLow -> surfaceContainer -> surfaceHigh).
      • Material Design 3 Controls: Pill navigation, expanding-thumb switches
        with checkmarks, expressive sliders with value pills, BuilderSans &
        RobotoMono typography, and MaterialIcons-Regular.ttf ligatures.
      • Standalone & Modular: 100% API-compatible with Potassium Hub suites.
      • Integrated Config / Save Manager: JSON persistence via writefile/readfile.
      • Unified Unload & Panic Hook: Safe disconnection of all threads and UIs.
    ══════════════════════════════════════════════════════════════════════
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local LocalPlayer = Players.LocalPlayer

-- Clean previous instances with the same tag
if getgenv and getgenv()._LiquidGlassUIInstance then
    pcall(function()
        getgenv()._LiquidGlassUIInstance:Destroy()
    end)
    getgenv()._LiquidGlassUIInstance = nil
end

local LiquidGlass = {}
LiquidGlass.__index = LiquidGlass

-- Fixed Sakura Rose M3 Tonal Palette (Hue 345)
local Theme = {
    Surface = Color3.fromRGB(36, 25, 31),
    SurfaceLow = Color3.fromRGB(45, 31, 38),
    SurfaceContainer = Color3.fromRGB(54, 38, 46),
    SurfaceHigh = Color3.fromRGB(66, 47, 57),

    Primary = Color3.fromRGB(244, 167, 196),
    PrimaryContainer = Color3.fromRGB(108, 49, 76),
    OnPrimary = Color3.fromRGB(64, 24, 42),
    OnPrimaryContainer = Color3.fromRGB(252, 222, 234),

    SecondaryContainer = Color3.fromRGB(88, 52, 69),
    OnSecondaryContainer = Color3.fromRGB(249, 226, 236),

    OnSurface = Color3.fromRGB(246, 232, 238),
    OnSurfaceVariant = Color3.fromRGB(205, 174, 187),
    Outline = Color3.fromRGB(132, 98, 113),

    Success = Color3.fromRGB(145, 220, 185),
    Warning = Color3.fromRGB(255, 200, 120),
    Danger = Color3.fromRGB(242, 140, 155),
}

-- Typography & Material Icons (OpenType Ligatures)
local FONT_SANS = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
local FONT_BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
local FONT_MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)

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

local function Tween(obj, info, props)
    local tw = TweenService:Create(obj, info, props)
    tw:Play()
    return tw
end

local function MakeRounded(instance, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = instance
    return corner
end

local function MakeStroke(instance, color, trans, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = color or Theme.SurfaceHigh
    stroke.Transparency = trans or 0
    stroke.Thickness = thickness or 1
    stroke.Parent = instance
    return stroke
end

local function MakeIcon(parent, ligature, sizePx, col, fallback)
    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.fromOffset(sizePx + 4, sizePx + 4)
    lbl.TextSize = sizePx
    lbl.TextColor3 = col or Theme.OnSurface
    lbl.TextXAlignment = Enum.TextXAlignment.Center
    lbl.TextYAlignment = Enum.TextYAlignment.Center
    if iconFontLoaded and iconFontFace then
        lbl.FontFace = iconFontFace
        lbl.Text = ligature
    else
        lbl.FontFace = FONT_BOLD
        lbl.Text = fallback or string.upper(string.sub(ligature, 1, 1))
    end
    lbl.Parent = parent
    return lbl
end

function LiquidGlass.new(config)
    config = config or {}
    local self = setmetatable({}, LiquidGlass)

    self.Title = config.Title or "SAKURA HUB"
    self.Subtitle = config.Subtitle or "Sakura Rose · Material Design 3"
    self.Keybind = config.Keybind or Enum.KeyCode.RightControl
    self.PanicKey = config.PanicKey or Enum.KeyCode.End
    self.ConfigFolder = config.ConfigFolder or "Default"
    self.Size = config.Size or UDim2.fromOffset(620, 400)
    self.Tabs = {}
    self.ActiveTab = nil
    self.Visible = true
    self.Minimized = false
    self.Connections = {}
    self.UnloadHooks = {}
    self.Flags = {}

    local targetParent = CoreGui
    if type(gethui) == "function" then
        local ok, h = pcall(gethui)
        if ok and h then targetParent = h end
    elseif not pcall(function() return CoreGui:GetChildren() end) then
        targetParent = LocalPlayer:WaitForChild("PlayerGui")
    end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "SakuraMD3_" .. math.random(10000, 99999)
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.DisplayOrder = 110
    screenGui.Parent = targetParent
    self.ScreenGui = screenGui

    if getgenv then
        getgenv()._LiquidGlassUIInstance = screenGui
    end

    -- Soft Shadow
    local shadow = Instance.new("ImageLabel")
    shadow.Name = "DropShadow"
    shadow.AnchorPoint = Vector2.new(0.5, 0.5)
    shadow.Position = UDim2.fromScale(0.5, 0.5)
    shadow.Size = self.Size + UDim2.fromOffset(44, 44)
    shadow.BackgroundTransparency = 1
    shadow.Image = "rbxassetid://1316045217"
    shadow.ImageColor3 = Color3.fromRGB(12, 6, 10)
    shadow.ImageTransparency = 0.45
    shadow.ScaleType = Enum.ScaleType.Slice
    shadow.SliceCenter = Rect.new(10, 10, 118, 118)
    shadow.Parent = screenGui
    self.Shadow = shadow

    -- Main Window
    local main = Instance.new("Frame")
    main.Name = "MainWindow"
    main.AnchorPoint = Vector2.new(0.5, 0.5)
    main.Position = UDim2.fromScale(0.5, 0.5)
    main.Size = self.Size
    main.BackgroundColor3 = Theme.Surface
    main.BackgroundTransparency = 0
    main.BorderSizePixel = 0
    main.ClipsDescendants = true
    main.Parent = screenGui
    self.Main = main

    MakeRounded(main, 24)
    MakeStroke(main, Theme.SurfaceHigh, 0, 1)

    local uiScale = Instance.new("UIScale")
    uiScale.Scale = 1
    uiScale.Parent = main
    local function updateScale()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        uiScale.Scale = math.clamp(math.min(vp.X / 1180, vp.Y / 740), 0.78, 1.12)
    end
    updateScale()
    if workspace.CurrentCamera then
        table.insert(self.Connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
    end

    -- Minimized Pill
    local miniPill = Instance.new("TextButton")
    miniPill.Name = "MiniPill"
    miniPill.AnchorPoint = Vector2.new(0.5, 0.5)
    miniPill.Position = UDim2.fromOffset(110, 76)
    miniPill.Size = UDim2.fromOffset(162, 34)
    miniPill.BackgroundColor3 = Theme.Surface
    miniPill.Text = ""
    miniPill.AutoButtonColor = false
    miniPill.Visible = false
    miniPill.Parent = screenGui
    MakeRounded(miniPill, 999)
    MakeStroke(miniPill, Theme.Primary, 0.25, 1)
    local mIco = MakeIcon(miniPill, "auto_awesome", 15, Theme.Primary, "*")
    mIco.Position = UDim2.fromOffset(10, 7)
    local mTxt = Instance.new("TextLabel")
    mTxt.Size = UDim2.new(1, -38, 1, 0)
    mTxt.Position = UDim2.fromOffset(32, 0)
    mTxt.BackgroundTransparency = 1
    mTxt.Text = self.Title
    mTxt.FontFace = FONT_BOLD
    mTxt.TextSize = 12
    mTxt.TextColor3 = Theme.OnSurface
    mTxt.TextXAlignment = Enum.TextXAlignment.Left
    mTxt.Parent = miniPill
    self.MiniPill = miniPill

    -- Top App Bar
    local header = Instance.new("Frame")
    header.Name = "TopAppBar"
    header.Size = UDim2.new(1, 0, 0, 52)
    header.BackgroundColor3 = Theme.SurfaceLow
    header.BorderSizePixel = 0
    header.Parent = main

    local avatar = Instance.new("Frame")
    avatar.Size = UDim2.fromOffset(34, 34)
    avatar.Position = UDim2.fromOffset(14, 9)
    avatar.BackgroundColor3 = Theme.PrimaryContainer
    avatar.BorderSizePixel = 0
    avatar.Parent = header
    MakeRounded(avatar, 12)
    local avIco = MakeIcon(avatar, "auto_awesome", 18, Theme.OnPrimaryContainer, "✦")
    avIco.AnchorPoint = Vector2.new(0.5, 0.5)
    avIco.Position = UDim2.fromScale(0.5, 0.5)

    local title = Instance.new("TextLabel")
    title.Name = "AppTitle"
    title.Size = UDim2.new(1, -150, 0, 18)
    title.Position = UDim2.fromOffset(58, 9)
    title.BackgroundTransparency = 1
    title.Text = self.Title
    title.TextColor3 = Theme.OnSurface
    title.FontFace = FONT_BOLD
    title.TextSize = 14
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local subtitle = Instance.new("TextLabel")
    subtitle.Name = "AppSubtitle"
    subtitle.Size = UDim2.new(1, -150, 0, 14)
    subtitle.Position = UDim2.fromOffset(58, 28)
    subtitle.BackgroundTransparency = 1
    subtitle.Text = self.Subtitle
    subtitle.TextColor3 = Theme.OnSurfaceVariant
    subtitle.FontFace = FONT_SANS
    subtitle.TextSize = 11
    subtitle.TextXAlignment = Enum.TextXAlignment.Left
    subtitle.Parent = header

    local minBtn = Instance.new("TextButton")
    minBtn.Name = "MinimizeButton"
    minBtn.Size = UDim2.fromOffset(28, 28)
    minBtn.Position = UDim2.new(1, -74, 0.5, -14)
    minBtn.BackgroundColor3 = Theme.SurfaceContainer
    minBtn.Text = ""
    minBtn.AutoButtonColor = false
    minBtn.Parent = header
    MakeRounded(minBtn, 999)
    local minIco = MakeIcon(minBtn, "remove", 15, Theme.OnSurfaceVariant, "-")
    minIco.AnchorPoint = Vector2.new(0.5, 0.5)
    minIco.Position = UDim2.fromScale(0.5, 0.5)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Name = "CloseButton"
    closeBtn.Size = UDim2.fromOffset(28, 28)
    closeBtn.Position = UDim2.new(1, -38, 0.5, -14)
    closeBtn.BackgroundColor3 = Theme.SurfaceContainer
    closeBtn.Text = ""
    closeBtn.AutoButtonColor = false
    closeBtn.Parent = header
    MakeRounded(closeBtn, 999)
    local clIco = MakeIcon(closeBtn, "close", 15, Theme.Danger, "X")
    clIco.AnchorPoint = Vector2.new(0.5, 0.5)
    clIco.Position = UDim2.fromScale(0.5, 0.5)

    minBtn.MouseButton1Click:Connect(function()
        self.Minimized = true
        self.Visible = false
        main.Visible = false
        shadow.Visible = false
        miniPill.Visible = true
    end)

    miniPill.MouseButton1Click:Connect(function()
        self.Minimized = false
        self.Visible = true
        miniPill.Visible = false
        main.Visible = true
        shadow.Visible = true
    end)

    closeBtn.MouseButton1Click:Connect(function()
        self:Toggle()
    end)

    -- Viewport-clamped Dragging
    local function attachDrag(handle, target, syncTarget)
        local dragging, dragStart, startPos = false, nil, nil
        table.insert(self.Connections, handle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = target.Position
            end
        end))
        table.insert(self.Connections, UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local delta = input.Position - dragStart
                local cam = workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
                local absSize = target.AbsoluteSize
                local baseX = startPos.X.Scale * vp.X + startPos.X.Offset + delta.X
                local baseY = startPos.Y.Scale * vp.Y + startPos.Y.Offset + delta.Y
                local halfW = absSize.X * target.AnchorPoint.X
                local halfH = absSize.Y * target.AnchorPoint.Y
                local newPos = UDim2.fromOffset(
                    math.clamp(baseX, halfW + 6, math.max(halfW + 6, vp.X - absSize.X + halfW - 6)),
                    math.clamp(baseY, halfH + 6, math.max(halfH + 6, vp.Y - absSize.Y + halfH - 6))
                )
                target.Position = newPos
                if syncTarget then syncTarget.Position = newPos end
            end
        end))
        table.insert(self.Connections, UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))
    end
    attachDrag(header, main, shadow)
    attachDrag(miniPill, miniPill, nil)

    -- Sidebar (Tonal Navigation Rail)
    local rail = Instance.new("Frame")
    rail.Name = "NavigationRail"
    rail.Size = UDim2.new(0, 152, 1, -52)
    rail.Position = UDim2.fromOffset(0, 52)
    rail.BackgroundColor3 = Theme.SurfaceLow
    rail.BorderSizePixel = 0
    rail.Parent = main

    local railList = Instance.new("UIListLayout")
    railList.Padding = UDim.new(0, 6)
    railList.HorizontalAlignment = Enum.HorizontalAlignment.Center
    railList.Parent = rail

    local railPad = Instance.new("UIPadding")
    railPad.PaddingTop = UDim.new(0, 10)
    railPad.Parent = rail

    -- Content Viewport
    local viewport = Instance.new("Frame")
    viewport.Name = "ContentViewport"
    viewport.Size = UDim2.new(1, -162, 1, -62)
    viewport.Position = UDim2.fromOffset(157, 57)
    viewport.BackgroundTransparency = 1
    viewport.Parent = main
    self.Viewport = viewport
    self.Rail = rail

    -- Keybind Toggle Listener & Panic Listener (with TextBox focus guard)
    local keyConn = UserInputService.InputBegan:Connect(function(input, processed)
        if processed or UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == self.Keybind then
            self:Toggle()
        elseif input.KeyCode == self.PanicKey then
            self:Unload()
        end
    end)
    table.insert(self.Connections, keyConn)

    return self
end

function LiquidGlass:Toggle()
    if self.Minimized then
        self.Minimized = false
        self.MiniPill.Visible = false
        self.Visible = true
    else
        self.Visible = not self.Visible
    end

    if self.Visible then
        self.Main.Visible = true
        self.Shadow.Visible = true
        Tween(self.Shadow, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            ImageTransparency = 0.45
        })
    else
        Tween(self.Shadow, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
            ImageTransparency = 1
        })
        self.Main.Visible = false
        self.Shadow.Visible = false
    end
end

-- ====================================================================
-- UNLOAD & PANIC SYSTEM
-- ====================================================================
function LiquidGlass:OnUnload(callback)
    if typeof(callback) == "function" then
        table.insert(self.UnloadHooks, callback)
    end
end

function LiquidGlass:Unload()
    if self._AutoSaveTask then
        pcall(task.cancel, self._AutoSaveTask)
        self._AutoSaveTask = nil
    end

    for _, hook in ipairs(self.UnloadHooks) do
        pcall(hook)
    end
    self.UnloadHooks = {}

    for _, conn in ipairs(self.Connections) do
        pcall(function() conn:Disconnect() end)
    end
    self.Connections = {}

    if self.ScreenGui then
        pcall(function() self.ScreenGui:Destroy() end)
        self.ScreenGui = nil
    end

    if getgenv then
        getgenv()._LiquidGlassUIInstance = nil
    end
end

LiquidGlass.Destroy = LiquidGlass.Unload

-- ====================================================================
-- CONFIG / SAVE MANAGER
-- ====================================================================
local function EnsureConfigFolder(folderName)
    if typeof(makefolder) == "function" and typeof(isfolder) == "function" then
        if not isfolder("potassium_hub") then makefolder("potassium_hub") end
        if not isfolder("potassium_hub/configs") then makefolder("potassium_hub/configs") end
        local target = "potassium_hub/configs/" .. folderName
        if not isfolder(target) then makefolder(target) end
        return target
    end
    return nil
end

function LiquidGlass:SaveConfig(configName)
    configName = configName or "default"
    local dir = EnsureConfigFolder(self.ConfigFolder)
    if not dir or typeof(writefile) ~= "function" then return false end

    local data = {}
    for flag, entry in pairs(self.Flags) do
        if entry.Get then
            data[flag] = entry.Get()
        end
    end

    local ok, encoded = pcall(function()
        return HttpService:JSONEncode(data)
    end)
    if ok and encoded then
        writefile(dir .. "/" .. configName .. ".json", encoded)
        self:Notify("Config Saved", "Saved preset '" .. configName .. "' successfully.", 2)
        return true
    end
    return false
end

function LiquidGlass:LoadConfig(configName)
    configName = configName or "default"
    local dir = EnsureConfigFolder(self.ConfigFolder)
    if not dir or typeof(readfile) ~= "function" or typeof(isfile) ~= "function" then return false end

    local path = dir .. "/" .. configName .. ".json"
    if not isfile(path) then return false end

    local ok, content = pcall(readfile, path)
    if not ok or not content then return false end

    local decodeOk, data = pcall(function()
        return HttpService:JSONDecode(content)
    end)
    if decodeOk and typeof(data) == "table" then
        for flag, val in pairs(data) do
            local entry = self.Flags[flag]
            if entry and entry.Set then
                pcall(entry.Set, val)
            end
        end
        self:Notify("Config Loaded", "Loaded preset '" .. configName .. "' successfully.", 2)
        return true
    end
    return false
end

function LiquidGlass:AutoSave(enable, interval)
    if self._AutoSaveTask then
        pcall(task.cancel, self._AutoSaveTask)
        self._AutoSaveTask = nil
    end
    if enable then
        interval = interval or 10
        self._AutoSaveTask = task.spawn(function()
            while true do
                task.wait(interval)
                pcall(function() self:SaveConfig("autosave") end)
            end
        end)
    end
end

-- ====================================================================
-- TAB CREATION
-- ====================================================================
function LiquidGlass:CreateTab(name, iconText)
    local tab = {}
    iconText = iconText or "•"

    local railBtn = Instance.new("TextButton")
    railBtn.Name = "Tab_" .. name
    railBtn.Size = UDim2.new(1, -16, 0, 36)
    railBtn.BackgroundColor3 = Theme.SurfaceLow
    railBtn.AutoButtonColor = false
    railBtn.Text = ""
    railBtn.Parent = self.Rail
    MakeRounded(railBtn, 999)

    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.fromOffset(22, 22)
    icon.Position = UDim2.fromOffset(12, 7)
    icon.BackgroundTransparency = 1
    icon.Text = iconText
    icon.TextColor3 = Theme.OnSurfaceVariant
    icon.FontFace = FONT_BOLD
    icon.TextSize = 13
    icon.Parent = railBtn

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -44, 1, 0)
    label.Position = UDim2.fromOffset(38, 0)
    label.BackgroundTransparency = 1
    label.Text = name
    label.TextColor3 = Theme.OnSurfaceVariant
    label.FontFace = FONT_BOLD
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = railBtn

    local page = Instance.new("ScrollingFrame")
    page.Name = "Page_" .. name
    page.Size = UDim2.fromScale(1, 1)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = Theme.Outline
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.fromOffset(0, 0)
    page.Visible = false
    page.Parent = self.Viewport

    local pageList = Instance.new("UIListLayout")
    pageList.Padding = UDim.new(0, 8)
    pageList.SortOrder = Enum.SortOrder.LayoutOrder
    pageList.Parent = page

    local pagePad = Instance.new("UIPadding")
    pagePad.PaddingTop = UDim.new(0, 4)
    pagePad.PaddingRight = UDim.new(0, 8)
    pagePad.PaddingBottom = UDim.new(0, 8)
    pagePad.Parent = page

    local activePill = Instance.new("Frame")
    activePill.Name = "ActivePill"
    activePill.Size = UDim2.new(0, 4, 0, 18)
    activePill.Position = UDim2.fromOffset(5, 9)
    activePill.BackgroundColor3 = Theme.Primary
    activePill.BorderSizePixel = 0
    activePill.Visible = false
    activePill.Parent = railBtn
    MakeRounded(activePill, 999)

    local function Select()
        for _, otherTab in ipairs(self.Tabs) do
            otherTab.Page.Visible = false
            otherTab.ActivePill.Visible = false
            Tween(otherTab.RailBtn, TweenInfo.new(0.18), { BackgroundColor3 = Theme.SurfaceLow })
            Tween(otherTab.Label, TweenInfo.new(0.18), { TextColor3 = Theme.OnSurfaceVariant })
            Tween(otherTab.Icon, TweenInfo.new(0.18), { TextColor3 = Theme.OnSurfaceVariant })
        end

        page.Visible = true
        activePill.Visible = true
        Tween(railBtn, TweenInfo.new(0.18), { BackgroundColor3 = Theme.SecondaryContainer })
        Tween(label, TweenInfo.new(0.18), { TextColor3 = Theme.OnSecondaryContainer })
        Tween(icon, TweenInfo.new(0.18), { TextColor3 = Theme.Primary })
        self.ActiveTab = tab
    end

    railBtn.MouseButton1Click:Connect(Select)

    tab.Page = page
    tab.RailBtn = railBtn
    tab.Label = label
    tab.Icon = icon
    tab.ActivePill = activePill

    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then Select() end

    -- ================================================================
    -- COMPONENT FACTORIES (SAKURA MD3 CONTROLS)
    -- ================================================================
    function tab:AddSection(text)
        local header = Instance.new("TextLabel")
        header.Size = UDim2.new(1, 0, 0, 22)
        header.BackgroundTransparency = 1
        header.Text = string.upper(text)
        header.TextColor3 = Theme.Primary
        header.FontFace = FONT_BOLD
        header.TextSize = 10
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.Parent = page

        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 6)
        pad.PaddingTop = UDim.new(0, 4)
        pad.Parent = header
        return header
    end

    function tab:AddButton(text, callback)
        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 40)
        card.BackgroundColor3 = Theme.SurfaceContainer
        card.BorderSizePixel = 0
        card.Parent = page
        MakeRounded(card, 16)

        local b = Instance.new("TextButton")
        b.Size = UDim2.fromScale(1, 1)
        b.BackgroundTransparency = 1
        b.Text = text
        b.TextColor3 = Theme.OnSurface
        b.FontFace = FONT_BOLD
        b.TextSize = 12
        b.AutoButtonColor = false
        b.Parent = card

        b.MouseEnter:Connect(function()
            Tween(card, TweenInfo.new(0.16), { BackgroundColor3 = Theme.SurfaceHigh })
        end)
        b.MouseLeave:Connect(function()
            Tween(card, TweenInfo.new(0.16), { BackgroundColor3 = Theme.SurfaceContainer })
        end)
        b.MouseButton1Click:Connect(function()
            Tween(card, TweenInfo.new(0.08), { BackgroundColor3 = Theme.PrimaryContainer })
            task.delay(0.1, function()
                Tween(card, TweenInfo.new(0.16), { BackgroundColor3 = Theme.SurfaceContainer })
            end)
            if callback then callback() end
        end)
        return b
    end

    function tab:AddToggle(text, default, callback, flag)
        local state = default or false

        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 48)
        card.BackgroundColor3 = Theme.SurfaceContainer
        card.BorderSizePixel = 0
        card.Parent = page
        MakeRounded(card, 16)

        local t = Instance.new("TextLabel")
        t.Size = UDim2.new(1, -74, 1, 0)
        t.Position = UDim2.fromOffset(14, 0)
        t.BackgroundTransparency = 1
        t.Text = text
        t.TextColor3 = Theme.OnSurface
        t.FontFace = FONT_SANS
        t.TextSize = 12
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.Parent = card

        -- M3 Expanding-Thumb Switch (48x28)
        local swTrack = Instance.new("TextButton")
        swTrack.Name = "SwitchTrack"
        swTrack.Size = UDim2.fromOffset(48, 28)
        swTrack.Position = UDim2.new(1, -60, 0.5, -14)
        swTrack.BackgroundColor3 = state and Theme.Primary or Theme.SurfaceHigh
        swTrack.Text = ""
        swTrack.AutoButtonColor = false
        swTrack.Parent = card
        MakeRounded(swTrack, 999)
        local swStroke = MakeStroke(swTrack, state and Theme.Primary or Theme.Outline, 0, 1.5)

        local thumb = Instance.new("Frame")
        thumb.Name = "Thumb"
        thumb.AnchorPoint = Vector2.new(0.5, 0.5)
        thumb.Size = state and UDim2.fromOffset(20, 20) or UDim2.fromOffset(14, 14)
        thumb.Position = state and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 14, 0.5, 0)
        thumb.BackgroundColor3 = state and Theme.OnPrimary or Theme.Outline
        thumb.BorderSizePixel = 0
        thumb.Parent = swTrack
        MakeRounded(thumb, 999)

        local checkIco = MakeIcon(thumb, "check", 13, Theme.PrimaryContainer, "v")
        checkIco.AnchorPoint = Vector2.new(0.5, 0.5)
        checkIco.Position = UDim2.fromScale(0.5, 0.5)
        checkIco.Visible = state

        local function UpdateState(val)
            state = val
            Tween(swTrack, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                BackgroundColor3 = state and Theme.Primary or Theme.SurfaceHigh
            })
            Tween(swStroke, TweenInfo.new(0.16), {
                Color = state and Theme.Primary or Theme.Outline
            })
            Tween(thumb, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Size = state and UDim2.fromOffset(20, 20) or UDim2.fromOffset(14, 14),
                Position = state and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 14, 0.5, 0),
                BackgroundColor3 = state and Theme.OnPrimary or Theme.Outline
            })
            checkIco.Visible = state
            if callback then callback(state) end
        end

        swTrack.MouseButton1Click:Connect(function()
            UpdateState(not state)
        end)

        local toggleObj = {
            Set = UpdateState,
            Get = function() return state end
        }
        if flag then self.Flags[flag] = toggleObj end
        return toggleObj
    end

    function tab:AddSlider(text, min, max, default, callback, flag)
        local value = default or min

        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 58)
        card.BackgroundColor3 = Theme.SurfaceContainer
        card.BorderSizePixel = 0
        card.Parent = page
        MakeRounded(card, 16)

        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, -88, 0, 20)
        label.Position = UDim2.fromOffset(14, 8)
        label.BackgroundTransparency = 1
        label.Text = text
        label.TextColor3 = Theme.OnSurface
        label.FontFace = FONT_SANS
        label.TextSize = 12
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Parent = card

        local valPill = Instance.new("Frame")
        valPill.Size = UDim2.fromOffset(56, 20)
        valPill.Position = UDim2.new(1, -68, 0, 8)
        valPill.BackgroundColor3 = Theme.PrimaryContainer
        valPill.BorderSizePixel = 0
        valPill.Parent = card
        MakeRounded(valPill, 999)

        local valLabel = Instance.new("TextLabel")
        valLabel.Size = UDim2.fromScale(1, 1)
        valLabel.BackgroundTransparency = 1
        valLabel.Text = tostring(value)
        valLabel.TextColor3 = Theme.OnPrimaryContainer
        valLabel.FontFace = FONT_MONO
        valLabel.TextSize = 11
        valLabel.TextXAlignment = Enum.TextXAlignment.Center
        valLabel.Parent = valPill

        -- M3 Expressive Slider Track (10px)
        local barTrack = Instance.new("Frame")
        barTrack.Size = UDim2.new(1, -28, 0, 10)
        barTrack.Position = UDim2.fromOffset(14, 38)
        barTrack.BackgroundColor3 = Theme.SurfaceHigh
        barTrack.BorderSizePixel = 0
        barTrack.Parent = card
        MakeRounded(barTrack, 999)

        local initPct = math.clamp((value - min) / math.max(max - min, 1e-6), 0, 1)
        local fill = Instance.new("Frame")
        fill.Size = UDim2.fromScale(initPct, 1)
        fill.BackgroundColor3 = Theme.Primary
        fill.BorderSizePixel = 0
        fill.Parent = barTrack
        MakeRounded(fill, 999)

        local thumbBar = Instance.new("Frame")
        thumbBar.AnchorPoint = Vector2.new(0.5, 0.5)
        thumbBar.Size = UDim2.fromOffset(4, 20)
        thumbBar.Position = UDim2.fromScale(initPct, 0.5)
        thumbBar.BackgroundColor3 = Theme.Primary
        thumbBar.BorderSizePixel = 0
        thumbBar.Parent = barTrack
        MakeRounded(thumbBar, 999)
        MakeStroke(thumbBar, Theme.SurfaceContainer, 0, 2.5)

        local hitArea = Instance.new("TextButton")
        hitArea.Size = UDim2.new(1, -20, 0, 26)
        hitArea.Position = UDim2.fromOffset(10, 30)
        hitArea.BackgroundTransparency = 1
        hitArea.Text = ""
        hitArea.Parent = card

        local draggingSlider = false
        local function UpdateFromInput(input)
            local relX = math.clamp(input.Position.X - barTrack.AbsolutePosition.X, 0, math.max(barTrack.AbsoluteSize.X, 1))
            local pct = relX / math.max(barTrack.AbsoluteSize.X, 1)
            value = math.floor(min + (max - min) * pct)
            valLabel.Text = tostring(value)
            fill.Size = UDim2.fromScale(pct, 1)
            thumbBar.Position = UDim2.fromScale(pct, 0.5)
            if callback then callback(value) end
        end

        table.insert(self.Connections, hitArea.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                draggingSlider = true
                UpdateFromInput(input)
            end
        end))
        table.insert(self.Connections, UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                draggingSlider = false
            end
        end))
        table.insert(self.Connections, UserInputService.InputChanged:Connect(function(input)
            if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                UpdateFromInput(input)
            end
        end))

        local sliderObj = {
            Set = function(val)
                value = math.clamp(val, min, max)
                valLabel.Text = tostring(value)
                local pct = (value - min) / math.max(max - min, 1e-6)
                fill.Size = UDim2.fromScale(pct, 1)
                thumbBar.Position = UDim2.fromScale(pct, 0.5)
                if callback then callback(value) end
            end,
            Get = function() return value end
        }
        if flag then self.Flags[flag] = sliderObj end
        return sliderObj
    end

    function tab:AddDropdown(text, options, default, callback, flag)
        options = options or {}
        local current = default or options[1] or ""
        local isOpen = false

        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 48)
        card.BackgroundColor3 = Theme.SurfaceContainer
        card.BorderSizePixel = 0
        card.ClipsDescendants = true
        card.Parent = page
        MakeRounded(card, 16)

        local titleLabel = Instance.new("TextLabel")
        titleLabel.Size = UDim2.new(1, -148, 0, 48)
        titleLabel.Position = UDim2.fromOffset(14, 0)
        titleLabel.BackgroundTransparency = 1
        titleLabel.Text = text
        titleLabel.TextColor3 = Theme.OnSurface
        titleLabel.FontFace = FONT_SANS
        titleLabel.TextSize = 12
        titleLabel.TextXAlignment = Enum.TextXAlignment.Left
        titleLabel.Parent = card

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 126, 0, 28)
        btn.Position = UDim2.new(1, -138, 0, 10)
        btn.BackgroundColor3 = Theme.SecondaryContainer
        btn.Text = tostring(current) .. " ▾"
        btn.TextColor3 = Theme.OnSecondaryContainer
        btn.FontFace = FONT_BOLD
        btn.TextSize = 11
        btn.AutoButtonColor = false
        btn.Parent = card
        MakeRounded(btn, 999)

        local optList = Instance.new("Frame")
        optList.Size = UDim2.new(1, -28, 0, #options * 28)
        optList.Position = UDim2.fromOffset(14, 50)
        optList.BackgroundTransparency = 1
        optList.Parent = card

        local optLayout = Instance.new("UIListLayout")
        optLayout.Padding = UDim.new(0, 4)
        optLayout.Parent = optList

        local function SetOption(opt)
            current = opt
            btn.Text = tostring(opt) .. (isOpen and " ▴" or " ▾")
            if callback then callback(opt) end
        end

        local function ToggleOpen()
            isOpen = not isOpen
            btn.Text = tostring(current) .. (isOpen and " ▴" or " ▾")
            local targetH = isOpen and (52 + #options * 32 + 6) or 48
            Tween(card, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Size = UDim2.new(1, 0, 0, targetH)
            })
        end

        btn.MouseButton1Click:Connect(ToggleOpen)

        for _, opt in ipairs(options) do
            local optBtn = Instance.new("TextButton")
            optBtn.Size = UDim2.new(1, 0, 0, 28)
            optBtn.BackgroundColor3 = Theme.SurfaceHigh
            optBtn.Text = tostring(opt)
            optBtn.TextColor3 = Theme.OnSurface
            optBtn.FontFace = FONT_SANS
            optBtn.TextSize = 11
            optBtn.AutoButtonColor = false
            optBtn.Parent = optList
            MakeRounded(optBtn, 12)

            optBtn.MouseButton1Click:Connect(function()
                SetOption(opt)
                ToggleOpen()
            end)
        end

        local dropdownObj = {
            Set = SetOption,
            Get = function() return current end
        }
        if flag then self.Flags[flag] = dropdownObj end
        return dropdownObj
    end

    return tab
end

-- Notification Toast System (Sakura M3 Snackbar/Toast)
function LiquidGlass:Notify(title, message, duration)
    if not self.ScreenGui then return end
    duration = duration or 3
    local toast = Instance.new("Frame")
    toast.Name = "ToastNotification"
    toast.Size = UDim2.fromOffset(276, 58)
    toast.Position = UDim2.new(1, 310, 1, -24)
    toast.AnchorPoint = Vector2.new(1, 1)
    toast.BackgroundColor3 = Theme.SurfaceLow
    toast.BorderSizePixel = 0
    toast.Parent = self.ScreenGui

    MakeRounded(toast, 16)
    MakeStroke(toast, Theme.Primary, 0.35, 1)

    local t = Instance.new("TextLabel")
    t.Size = UDim2.new(1, -24, 0, 18)
    t.Position = UDim2.fromOffset(14, 9)
    t.BackgroundTransparency = 1
    t.Text = title
    t.TextColor3 = Theme.OnSurface
    t.FontFace = FONT_BOLD
    t.TextSize = 12
    t.TextXAlignment = Enum.TextXAlignment.Left
    t.Parent = toast

    local m = Instance.new("TextLabel")
    m.Size = UDim2.new(1, -24, 0, 16)
    m.Position = UDim2.fromOffset(14, 29)
    m.BackgroundTransparency = 1
    m.Text = message
    m.TextColor3 = Theme.OnSurfaceVariant
    m.FontFace = FONT_SANS
    m.TextSize = 11
    m.TextXAlignment = Enum.TextXAlignment.Left
    m.Parent = toast

    Tween(toast, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Position = UDim2.new(1, -24, 1, -24)
    })

    task.delay(duration, function()
        if toast and toast.Parent then
            local tw = Tween(toast, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
                Position = UDim2.new(1, 310, 1, -24)
            })
            tw.Completed:Connect(function()
                if toast then toast:Destroy() end
            end)
        end
    end)
end

return LiquidGlass
