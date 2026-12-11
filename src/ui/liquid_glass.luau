-- Shared floating interface. The import path and original control API are stable.
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local TextService = game:GetService("TextService")

local env = (type(getgenv) == "function" and getgenv()) or _G
local UI = {}
UI.__index = UI
UI.Version = "4.0.0"

local Theme = {
    Surface = Color3.fromRGB(18, 20, 24),
    SurfaceLow = Color3.fromRGB(14, 14, 16),
    SurfaceContainer = Color3.fromRGB(29, 30, 34),
    SurfaceHigh = Color3.fromRGB(40, 42, 47),
    Primary = Color3.fromRGB(243, 245, 249),
    PrimaryContainer = Color3.fromRGB(48, 50, 56),
    OnPrimary = Color3.fromRGB(24, 25, 29),
    OnPrimaryContainer = Color3.fromRGB(243, 245, 249),
    SecondaryContainer = Color3.fromRGB(40, 42, 47),
    OnSecondaryContainer = Color3.fromRGB(243, 245, 249),
    OnSurface = Color3.fromRGB(243, 245, 249),
    OnSurfaceVariant = Color3.fromRGB(174, 175, 179),
    Muted = Color3.fromRGB(119, 120, 124),
    Outline = Color3.fromRGB(38, 40, 44),
    Success = Color3.fromRGB(181, 210, 192),
    Warning = Color3.fromRGB(226, 203, 160),
    Danger = Color3.fromRGB(244, 134, 142),
}
UI.Theme = Theme

local Fonts = {
    Regular = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Regular),
    Medium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
    Semibold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold),
    Mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Regular),
}
local Icons = {
    home = "\u{E0F8}", combat = "\u{E0B0}", visuals = "\u{E0BE}", movement = "\u{E1B4}",
    weapons = "\u{E1B4}", folder = "\u{E0DC}", settings = "\u{E158}", save = "\u{E151}",
    load = "\u{E0B6}", refresh = "\u{E149}", power = "\u{E144}", keyboard = "\u{E284}",
    check = "\u{E070}", down = "\u{E071}",
}
local AssetFiles = {"inter-regular.ttf", "inter-medium.ttf", "inter-semibold.ttf", "lucide.ttf", "marble.png", "marble-loop.png"}
local FontFiles = {"inter-regular.ttf", "inter-medium.ttf", "inter-semibold.ttf", "lucide.ttf"}
local AssetURLs = {}
local assetsReady = false
local AssetBase = "https://raw.githubusercontent.com/goggi22/potassium-hub/main/assets/reference/"
local AssetFolder = "potassium_hub/assets/reference-v1"
local Control = {}
Control.__index = Control
local Tab = {}
Tab.__index = Tab

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function create(className, properties, parent)
    local object = Instance.new(className)
    for key, value in pairs(properties or {}) do object[key] = value end
    object.Parent = parent
    return object
end

local function round(object, radius)
    return create("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
end

local function outline(object, color, opacity)
    return create("UIStroke", {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = color or Theme.Outline,
        Thickness = 1, Transparency = opacity or 0,
    }, object)
end

local function keyCode(value)
    if typeof(value) == "EnumItem" and value.EnumType == Enum.KeyCode then return value end
    if type(value) == "string" then
        if value == "None" then return Enum.KeyCode.Unknown end
        local name = value:match("Enum%.KeyCode%.(.+)") or value
        local ok, result = pcall(function() return Enum.KeyCode[name] end)
        if ok then return result end
    end
    return nil
end

local function readable(text)
    text = tostring(text or "")
    local start = 1
    for position, codepoint in utf8.codes(text) do
        if codepoint <= 32 or codepoint == 0xFE0F or codepoint == 0x200D
            or (codepoint >= 0x2000 and codepoint <= 0x2BFF) or codepoint >= 0x1F000 then
            start = position + #utf8.char(codepoint)
        else break end
    end
    return text:sub(start)
end

local function connect(self, signal, callback, owner)
    local connection = signal:Connect(function(...)
        if not self._Destroyed then callback(...) end
    end)
    if owner then
        self._Scoped[owner] = self._Scoped[owner] or {}
        table.insert(self._Scoped[owner], connection)
    else
        table.insert(self.Connections, connection)
    end
    return connection
end

local function pointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function released(active, input)
    return active and (active == input or (active.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType == active.UserInputType))
end

local function tween(self, object, properties, duration)
    local previous = self._Tweens[object]
    if previous then pcall(function() previous:Cancel() end) end
    if not self.Animations or duration == 0 then
        for key, value in pairs(properties) do object[key] = value end
        return
    end
    local animation = TweenService:Create(object, TweenInfo.new(duration or 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), properties)
    self._Tweens[object] = animation
    animation:Play()
end

local function label(self, parent, text, size, color, weight)
    local object = create("TextLabel", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = tostring(text or ""),
        FontFace = Fonts[weight or "Medium"], TextSize = size or 13,
        TextColor3 = color or Theme.OnSurface, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.fromScale(1, 1), ZIndex = parent.ZIndex + 1,
    }, parent)
    self._Text[object] = weight or "Medium"
    return object
end

local function icon(self, parent, name, size)
    local object = label(self, parent, string.upper(name:sub(1, 1)), size or 17, Theme.OnSurfaceVariant)
    object.Name = "Icon"
    object.TextXAlignment = Enum.TextXAlignment.Center
    object.TextTruncate = Enum.TextTruncate.None
    self._Icons[object] = name
    if Fonts.Icon then object.FontFace = Fonts.Icon; object.Text = Icons[name] or Icons.folder end
    return object
end

local function button(self, parent, name, text, width, height)
    local object = create("TextButton", {
        Name = name, Size = UDim2.fromOffset(width or 100, height or 30), Text = "",
        BackgroundColor3 = Theme.SurfaceContainer, BorderSizePixel = 0,
        AutoButtonColor = false, ZIndex = parent.ZIndex + 1,
    }, parent)
    round(object, (height or 30) / 2)
    if text then
        local caption = label(self, object, text, 12)
        caption.Name = "Caption"
        caption.Position = UDim2.fromOffset(8, 0)
        caption.Size = UDim2.new(1, -16, 1, 0)
        caption.TextXAlignment = Enum.TextXAlignment.Center
    end
    connect(self, object.MouseEnter, function() tween(self, object, {BackgroundColor3 = Theme.SurfaceHigh}) end, object)
    connect(self, object.MouseLeave, function() tween(self, object, {BackgroundColor3 = object:GetAttribute("IdleColor") or Theme.SurfaceContainer}) end, object)
    return object
end

local function card(self, parent, name, radius)
    local object = create("Frame", {
        Name = name, BorderSizePixel = 0, BackgroundColor3 = Theme.Surface,
        ZIndex = parent.ZIndex + 1,
    }, parent)
    round(object, radius or 16)
    outline(object)
    return object
end

local function disconnect(connection)
    if connection then pcall(function() connection:Disconnect() end) end
end

local function asset(name)
    if AssetURLs[name] then return AssetURLs[name] end
    if type(getcustomasset) ~= "function" then return nil end
    local ok, result = pcall(function()
        local supplied = env.PotassiumAssets
        local root = env.PotassiumAssetRoot
        local path = root and (root .. "/" .. name) or (AssetFolder .. "/" .. name)
        if type(isfile) == "function" and isfile(path) then return getcustomasset(path) end
        if type(writefile) ~= "function" then return nil end
        if type(makefolder) == "function" then
            for _, directory in ipairs({"potassium_hub", "potassium_hub/assets", AssetFolder}) do
                if type(isfolder) ~= "function" or not isfolder(directory) then pcall(makefolder, directory) end
            end
        end
        local bytes = supplied and supplied[name]
        if not bytes then
            local url = (env.PotassiumAssetBaseURL or AssetBase) .. name
            bytes = game:HttpGet(url)
        end
        if type(bytes) ~= "string" or #bytes < 20 then return nil end
        path = AssetFolder .. "/" .. name
        writefile(path, bytes)
        return getcustomasset(path)
    end)
    if ok and type(result) == "string" and #result > 0 then AssetURLs[name] = result end
    return AssetURLs[name]
end

local function loadAssets()
    if assetsReady then return end
    for _, name in ipairs(AssetFiles) do asset(name) end
    if type(writefile) == "function" and type(getcustomasset) == "function" then
        if type(makefolder) == "function" then
            for _, directory in ipairs({"potassium_hub", "potassium_hub/assets", AssetFolder}) do
                if type(isfolder) ~= "function" or not isfolder(directory) then pcall(makefolder, directory) end
            end
        end
        for index, name in ipairs(FontFiles) do
            local path = asset(name)
            if path then
                pcall(function()
                    local familyPath = AssetFolder .. "/" .. name .. ".json"
                    local weight = index == 2 and 500 or index == 3 and 600 or 400
                    writefile(familyPath, HttpService:JSONEncode({
                        name = index == 4 and "Lucide" or "Inter",
                        faces = {{name = "Regular", weight = weight, style = "normal", assetId = path}},
                    }))
                    local key = ({"Regular", "Medium", "Semibold", "Icon"})[index]
                    Fonts[key] = Font.new(getcustomasset(familyPath), index == 2 and Enum.FontWeight.Medium or index == 3 and Enum.FontWeight.SemiBold or Enum.FontWeight.Regular)
                end)
            end
        end
    end
    assetsReady = true
end

function UI:_call(callback, ...)
    if self._Destroyed or not callback then return end
    local ok, message = pcall(callback, ...)
    if not ok then
        warn("[Potassium UI] " .. tostring(message))
        self:Notify("Action failed", tostring(message), 4)
    end
end

function UI:_later(seconds, callback)
    local handle
    handle = task.delay(seconds, function()
        self._Tasks[handle] = nil
        if not self._Destroyed then callback() end
    end)
    self._Tasks[handle] = true
    return handle
end

function UI:_viewportSize()
    local camera = workspace.CurrentCamera
    return camera and camera.ViewportSize or Vector2.new(1280, 720)
end

function UI:_forgetMeasurement(object)
    local measurement = self._Measurements[object]
    if not measurement then return end
    self._Measurements[object] = nil
    if measurement.Handle then
        if measurement.Handle ~= coroutine.running() then pcall(task.cancel, measurement.Handle) end
        self._Tasks[measurement.Handle] = nil
    end
    if measurement.Parameters then measurement.Parameters:Destroy(); measurement.Parameters = nil end
end

function UI:_textHeight(object, width, size)
    size = object.TextSize or size
    if width <= 1 then return size + 2 end
    local text, font = object.Text, object.FontFace
    local measurement = self._Measurements[object]
    if measurement and measurement.Text == text and measurement.Font == font
        and measurement.Width == width and measurement.Size == size then
        return measurement.Height or measurement.Fallback
    end
    self:_forgetMeasurement(object)
    local ok, bounds = pcall(function()
        return TextService:GetTextSize(text, size, Enum.Font.SourceSans, Vector2.new(width, 10000))
    end)
    local fallback = ok and bounds and math.max(size + 2, bounds.Y + 2)
        or (size + 3) * math.max(1, math.ceil(#text * size * 0.52 / width))
    measurement = {Text = text, Font = font, Width = width, Size = size, Fallback = fallback}
    self._Measurements[object] = measurement
    measurement.Handle = task.defer(function()
        if self._Destroyed or self._Measurements[object] ~= measurement then return end
        local success, result = pcall(function()
            local parameters = Instance.new("GetTextBoundsParams")
            measurement.Parameters = parameters
            parameters.Text, parameters.Font = text, font
            parameters.Size, parameters.Width = size, width
            return TextService:GetTextBoundsAsync(parameters)
        end)
        if measurement.Parameters then measurement.Parameters:Destroy(); measurement.Parameters = nil end
        self._Tasks[measurement.Handle] = nil
        measurement.Handle = nil
        if self._Destroyed or self._Measurements[object] ~= measurement or not object.Parent then return end
        measurement.Height = success and result and finite(result.Y) and math.max(size + 2, result.Y + 2) or fallback
        self:_layout()
    end)
    self._Tasks[measurement.Handle] = true
    return fallback
end

function UI:_dispose(object)
    local descendants = object:GetDescendants()
    table.insert(descendants, object)
    for _, child in ipairs(descendants) do
        self:_forgetMeasurement(child)
        for _, connection in ipairs(self._Scoped[child] or {}) do disconnect(connection) end
        self._Scoped[child] = nil
        if self._Tweens[child] then pcall(function() self._Tweens[child]:Cancel() end) end
        self._Tweens[child], self._Text[child], self._Icons[child] = nil, nil, nil
    end
    object:Destroy()
end

function UI:_closePopup()
    if self._Capturing then
        local capturing = self._Capturing
        self._Capturing = nil
        capturing._Refresh()
    end
    local popup = self._Popup
    self._Popup = nil
    self.PopupLayer.Visible = false
    if popup then
        self:_dispose(popup.Frame)
    end
end

function UI:_placePopup()
    local popup = self._Popup
    if not popup then return end
    local viewport = self:_viewportSize()
    local position, size = popup.Anchor.AbsolutePosition, popup.Anchor.AbsoluteSize
    local width = math.min(popup.Width, math.max(100, viewport.X - 16))
    local height = math.min(popup.Height, math.max(64, viewport.Y - 16))
    local x = math.clamp(position.X + size.X - width, 8, math.max(8, viewport.X - width - 8))
    local y = position.Y + size.Y + 8
    if y + height > viewport.Y - 8 then y = position.Y - height - 8 end
    y = math.clamp(y, 8, math.max(8, viewport.Y - height - 8))
    popup.Frame.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
    popup.Frame.Size = UDim2.fromOffset(width, height)
end

function UI:_popup(anchor, width, height)
    self:_closePopup()
    local frame = card(self, self.PopupLayer, "Popup", 10)
    frame.ZIndex = 62
    self._Popup = {Frame = frame, Anchor = anchor, Width = width, Height = height}
    self.PopupLayer.Visible = true
    self:_placePopup()
    return frame
end

local function remember(self, flag, object, options)
    if not flag then return end
    object.Flag = flag
    self.Flags[flag] = object
    self._FlagOrder[#self._FlagOrder + 1] = flag
    if object.Kind == "toggle" then
        object.Favorite = options and options.Favorite == true or false
        if self._RequestedFavorites then
            object.Favorite = table.find(self._RequestedFavorites, flag) ~= nil
        end
        self:_updateDock()
    end
end

function UI:_positionRoot()
    local viewport = self:_viewportSize()
    local width, height = self._width * self._scale, self._height * self._scale
    local position = self._Position or Vector2.new(viewport.X / 2, viewport.Y / 2)
    position = Vector2.new(
        math.clamp(position.X, width / 2 + 8, math.max(width / 2 + 8, viewport.X - width / 2 - 8)),
        math.clamp(position.Y, height / 2 + 8, math.max(height / 2 + 8, viewport.Y - height / 2 - 8))
    )
    self.Main.Position = UDim2.fromOffset(math.floor(position.X), math.floor(position.Y))
    if self._Position then self._Position = position end
end

function UI:_layoutPage(tab)
    local width = self._width - 4
    local columns = self._Narrow and 1 or 2
    local cardWidth = columns == 2 and (width - 14) / 2 or width
    local bottoms = {0, 0}
    for _, section in ipairs(tab.Sections) do
        local column = columns == 2 and (bottoms[1] <= bottoms[2] and 1 or 2) or 1
        local height = 48
        local rowWidth = cardWidth - 32
        for _, row in ipairs(section.Rows) do
            local reserve = row.Reserve or 0
            local textWidth = math.max(30, rowWidth - reserve)
            local textHeight = self:_textHeight(row.Caption, textWidth, 13)
            local descriptionHeight = row.Description and self:_textHeight(row.Description, textWidth, 11.5) or 0
            local rowHeight = math.max(row.Height, textHeight + descriptionHeight + (row.Description and 15 or 12))
            row.Frame.Position = UDim2.fromOffset(16, height)
            row.Frame.Size = UDim2.new(1, -32, 0, rowHeight)
            if row.Kind == "slider" then
                row.Caption.Position = UDim2.fromOffset(0, 2)
                row.Caption.Size = UDim2.new(1, -96, 0, textHeight)
                if row.Description then
                    row.Description.Position = UDim2.fromOffset(0, textHeight + 5)
                    row.Description.Size = UDim2.new(1, -96, 0, descriptionHeight)
                end
                row.Track.Position = UDim2.new(0, 5, 1, -13)
                row.HitArea.Position = UDim2.new(0, 0, 1, -26)
                rowHeight = math.max(rowHeight, textHeight + descriptionHeight + 34)
                row.Frame.Size = UDim2.new(1, -32, 0, rowHeight)
            else
                row.Caption.Size = UDim2.new(1, -reserve, 0, textHeight)
                row.Caption.Position = UDim2.fromOffset(0, (rowHeight - textHeight - descriptionHeight - (row.Description and 3 or 0)) / 2)
                if row.Description then
                    row.Description.Position = UDim2.fromOffset(0, row.Caption.Position.Y.Offset + textHeight + 3)
                    row.Description.Size = UDim2.new(1, -reserve, 0, descriptionHeight)
                end
            end
            height += rowHeight
        end
        height += 12
        section.Frame.Position = UDim2.fromOffset((column - 1) * (cardWidth + 14), bottoms[column])
        section.Frame.Size = UDim2.fromOffset(cardWidth, height)
        bottoms[column] += height + 14
    end
    tab.Page.CanvasSize = UDim2.fromOffset(0, math.max(bottoms[1], bottoms[2]) + 2)
end

function UI:_layout()
    if self._Destroyed then return end
    local viewport = self:_viewportSize()
    self._width = math.min(self._PreferredWidth, math.max(300, viewport.X - 28))
    self._height = math.min(self._PreferredHeight, math.max(250, viewport.Y - 34))
    self._scale = math.min(1, (viewport.X - 16) / self._width, (viewport.Y - 16) / self._height)
    self._Narrow = viewport.X < 960 or self._width < 680
    self.Main.Size = UDim2.fromOffset(self._width, self._height)
    self.UIScale.Scale = self._scale
    self:_positionRoot()
    if self.MiniPill then
        local position = self.MiniPill.Position
        local size = self.MiniPill.AbsoluteSize
        self.MiniPill.Position = UDim2.fromOffset(
            math.clamp(position.X.Scale * viewport.X + position.X.Offset, 8, math.max(8, viewport.X - size.X - 8)),
            math.clamp(position.Y.Scale * viewport.Y + position.Y.Offset, 8, math.max(8, viewport.Y - size.Y - 8))
        )
    end
    self.Rail.CanvasSize = UDim2.fromOffset(#self.Tabs * 112 + 12, 0)
    for _, tab in ipairs(self.Tabs) do self:_layoutPage(tab) end
    self:_layoutDock()
    self:_placePopup()
    self:_layoutToasts()
end

function UI:_updateDock()
    if not self.Dock then return end
    for _, chip in ipairs(self._DockChips) do self:_dispose(chip) end
    self._DockChips = {}
    local favorites = {}
    for _, flag in ipairs(self._FlagOrder) do
        local entry = self.Flags[flag]
        if entry and entry.Kind == "toggle" and entry.Favorite then table.insert(favorites, entry) end
    end
    if #favorites == 0 and not self._RequestedFavorites then
        for _, flag in ipairs(self._FlagOrder) do
            local entry = self.Flags[flag]
            if entry and entry.Kind == "toggle" then table.insert(favorites, entry) end
            if #favorites == 3 then break end
        end
    end
    for index, entry in ipairs(favorites) do
        if index > 3 then break end
        local chip = button(self, self.Dock, "Favorite_" .. tostring(entry.Flag), entry.ShortLabel or entry.Caption.Text, 100, 28)
        chip:SetAttribute("Flag", entry.Flag)
        chip.Caption.TextXAlignment = Enum.TextXAlignment.Left
        chip.Caption.Position = UDim2.fromOffset(20, 0)
        chip.Caption.Size = UDim2.new(1, -26, 1, 0)
        chip.Caption.TextColor3 = entry.Get() and Theme.OnSurface or Theme.Muted
        local dot = create("Frame", {
            Name = "State", Size = UDim2.fromOffset(5, 5), Position = UDim2.new(0, 8, 0.5, -2),
            BorderSizePixel = 0, BackgroundColor3 = entry.Get() and Theme.Primary or Theme.Muted, ZIndex = chip.ZIndex + 1,
        }, chip)
        round(dot, 3)
        connect(self, chip.Activated, function() entry.Set(not entry.Get()) end, chip)
        entry._Chip = chip
        table.insert(self._DockChips, chip)
    end
    self:_layoutDock()
end

function UI:_layoutDock()
    local count = #self._DockChips
    local available = math.min(self._width - 8, 530)
    local chipWidth = math.min(100, math.max(50, (available - 150) / math.max(count, 1)))
    local total = count * (chipWidth + 4) + 142
    self.Dock.Size = UDim2.fromOffset(total, 44)
    for index, chip in ipairs(self._DockChips) do
        chip.Position = UDim2.fromOffset(8 + (index - 1) * (chipWidth + 4), 8)
        chip.Size = UDim2.fromOffset(chipWidth, 28)
    end
    self.SessionButton.Position = UDim2.fromOffset(total - 134, 8)
    self.HideButton.Position = UDim2.fromOffset(total - 62, 8)
end

function UI:SetFavorites(flags)
    self._RequestedFavorites = table.clone(flags or {})
    for flag, entry in pairs(self.Flags) do entry.Favorite = table.find(self._RequestedFavorites, flag) ~= nil end
    self:_updateDock()
end

function UI:SetStatus(text)
    self.Status.Text = tostring(text or "Current session")
end

function UI:SetVisible(visible)
    if self._Destroyed then return end
    self:_closePopup()
    self.Visible = visible == true
    self.Minimized = not self.Visible
    self.Main.Visible = self.Visible
    self.Backdrop.Visible = self.Visible
    self.MiniPill.Visible = not self.Visible
    if self._VisibilityChanged then self:_call(self._VisibilityChanged, self.Visible) end
end

function UI:Toggle()
    self:SetVisible(not self.Visible)
end

function UI:Minimize()
    self:SetVisible(false)
end

local function drag(self, handle, target, minimized)
    local held, startPointer, startPosition
    connect(self, handle.InputBegan, function(input)
        if not pointer(input) then return end
        held = input
        if minimized then self._PillWasDragged = false end
        startPointer = input.Position
        local size = self:_viewportSize()
        local position = target.Position
        startPosition = Vector2.new(position.X.Scale * size.X + position.X.Offset, position.Y.Scale * size.Y + position.Y.Offset)
    end)
    connect(self, UserInputService.InputChanged, function(input)
        if not held then return end
        if held.UserInputType == Enum.UserInputType.Touch and input ~= held then return end
        if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local delta = input.Position - startPointer
        local viewport = self:_viewportSize()
        if minimized then
            if math.abs(delta.X) > 5 or math.abs(delta.Y) > 5 then self._PillWasDragged = true end
            target.Position = UDim2.fromOffset(math.clamp(startPosition.X + delta.X, 8, math.max(8, viewport.X - 152)),
                math.clamp(startPosition.Y + delta.Y, 8, math.max(8, viewport.Y - 42)))
        else
            self._Position = Vector2.new(startPosition.X + delta.X, startPosition.Y + delta.Y)
            self:_positionRoot()
            self:_placePopup()
        end
    end)
    connect(self, UserInputService.InputEnded, function(input)
        if released(held, input) then held = nil end
    end)
end

function UI.new(config)
    config = config or {}
    local previous = env._PotassiumUIInstance or env._LiquidGlassUIInstance
    if previous then pcall(function() previous:Destroy() end) end
    local self = setmetatable({}, UI)
    self.Title = config.Title or "POTASSIUM"
    self.Subtitle = config.Subtitle or "Current session"
    self.ConfigFolder = config.ConfigFolder or "Default"
    self.Keybind = keyCode(config.Keybind) or Enum.KeyCode.RightControl
    self.PanicKey = keyCode(config.PanicKey) or Enum.KeyCode.End
    self.Animations = config.Animations ~= false
    self.Visible, self.Minimized = true, false
    self.Connections, self.UnloadHooks, self.Flags, self.Tabs = {}, {}, {}, {}
    self._Tasks, self._Tweens, self._Text, self._Icons, self._FlagOrder, self._Scoped = {}, {}, {}, {}, {}, {}
    self._Measurements = {}
    self._DockChips, self._Toasts = {}, {}
    self._PreferredWidth = math.max(780, config.Size and config.Size.X.Offset or 820)
    self._PreferredHeight = math.max(560, config.Size and config.Size.Y.Offset or 650)
    self._width, self._height, self._scale = self._PreferredWidth, self._PreferredHeight, 1
    self._VisibilityChanged = config.OnVisibilityChanged
    self._RequestedFavorites = config.Favorites and table.clone(config.Favorites) or nil

    local screen = create("ScreenGui", {
        Name = "PotassiumFloatingUI", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = config.DisplayOrder or 120,
    })
    local parentCandidates = {}
    if config.Parent then table.insert(parentCandidates, config.Parent) end
    if type(gethui) == "function" then
        local ok, parent = pcall(gethui)
        if ok and parent then table.insert(parentCandidates, parent) end
    end
    table.insert(parentCandidates, CoreGui)
    local player = Players.LocalPlayer
    if player then
        local playerGui = player:FindFirstChildOfClass("PlayerGui")
        if playerGui then table.insert(parentCandidates, playerGui) end
    end
    for _, parent in ipairs(parentCandidates) do
        if pcall(function() screen.Parent = parent end) then break end
    end
    if not screen.Parent then screen:Destroy(); error("Potassium UI could not mount a ScreenGui") end
    self.ScreenGui = screen
    env._PotassiumUIInstance = self
    env._LiquidGlassUIInstance = self

    self.Backdrop = create("Frame", {
        Name = "Backdrop", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0,
        BackgroundColor3 = Color3.fromRGB(4, 5, 8), BackgroundTransparency = 0.76,
        Active = true, ZIndex = 1,
    }, screen)
    self.Main = create("Frame", {
        Name = "FloatingWorkspace", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(self._width, self._height), BackgroundTransparency = 1,
        BorderSizePixel = 0, ZIndex = 2,
    }, screen)
    self.Shadow = create("Frame", {Name = "Shadow", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2}, self.Main)
    self.UIScale = create("UIScale", {Scale = 1}, self.Main)
    create("TextButton", {
        Name = "CursorRelease", Text = "", Modal = true, AutoButtonColor = false,
        BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1), ZIndex = 2,
    }, self.Main)

    self.HomeButton = button(self, self.Main, "Home", nil, 44, 44)
    self.HomeButton.Position = UDim2.fromOffset(0, 0)
    outline(self.HomeButton)
    local home = icon(self, self.HomeButton, "home", 20)
    home.Size, home.Position = UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0)
    connect(self, self.HomeButton.Activated, function() if self.Tabs[1] then self.Tabs[1]:Select() end end)
    self.SettingsButton = button(self, self.Main, "Settings", nil, 44, 44)
    self.SettingsButton.Position = UDim2.new(1, -44, 0, 0)
    outline(self.SettingsButton)
    local settings = icon(self, self.SettingsButton, "settings", 20)
    settings.Size = UDim2.fromScale(1, 1)
    connect(self, self.SettingsButton.Activated, function()
        local selected = self.Tabs[#self.Tabs]
        for _, tab in ipairs(self.Tabs) do
            if tab.Name:lower():find("config") or tab.Name:lower():find("setting") then selected = tab; break end
        end
        if selected then selected:Select() end
    end)

    local navigation = card(self, self.Main, "Navigation", 23)
    navigation.Position = UDim2.fromOffset(56, 0)
    navigation.Size = UDim2.new(1, -112, 0, 44)
    navigation.ClipsDescendants = true
    self.Navigation = navigation
    local marble = create("ImageLabel", {
        Name = "Marble", BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1), Image = "", ImageTransparency = 0.14,
        ScaleType = Enum.ScaleType.Stretch, ZIndex = navigation.ZIndex + 1,
    }, navigation)
    round(marble, 23)
    self.Marble = marble
    self.Rail = create("ScrollingFrame", {
        Name = "NavigationTabs", BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10),
        ScrollBarThickness = 2, ScrollBarImageColor3 = Theme.Muted,
        ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.fromOffset(0, 0),
        ZIndex = marble.ZIndex + 1,
    }, navigation)

    self.TitleLabel = label(self, self.Main, self.Title, 12, Theme.OnSurface, "Semibold")
    self.TitleLabel.Position = UDim2.fromOffset(3, 66)
    self.TitleLabel.Size = UDim2.new(0.55, 0, 0, 20)
    self.Status = label(self, self.Main, self.Subtitle, 11, Theme.Muted, "Regular")
    self.Status.Position = UDim2.new(0.55, 0, 0, 66)
    self.Status.Size = UDim2.new(0.45, -4, 0, 20)
    self.Status.TextXAlignment = Enum.TextXAlignment.Right
    local handle = create("TextButton", {
        Name = "DragHandle", BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, 0, 0, 36),
        Position = UDim2.fromOffset(0, 54), ZIndex = 8,
    }, self.Main)
    drag(self, handle, self.Main)
    self.Viewport = create("Frame", {
        Name = "ContentViewport", BackgroundTransparency = 1, BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 98), Size = UDim2.new(1, 0, 1, -164), ZIndex = 3,
    }, self.Main)
    self.Dock = card(self, self.Main, "QuickDock", 23)
    self.Dock.AnchorPoint = Vector2.new(0.5, 1)
    self.Dock.Position = UDim2.new(0.5, 0, 1, 0)
    self.SessionButton = button(self, self.Dock, "Session", "Session", 68, 28)
    connect(self, self.SessionButton.Activated, function() if self.Tabs[#self.Tabs] then self.Tabs[#self.Tabs]:Select() end end)
    self.HideButton = button(self, self.Dock, "Hide", "hide", 54, 28)
    connect(self, self.HideButton.Activated, function() self:Minimize() end)
    self.MiniPill = button(self, screen, "MiniPill", self.Title, 144, 34)
    self.MiniPill.Position = UDim2.fromOffset(20, 60)
    self.MiniPill.Visible = false
    self.MiniPill.ZIndex = 50
    outline(self.MiniPill)
    drag(self, self.MiniPill, self.MiniPill, true)
    connect(self, self.MiniPill.Activated, function()
        if self._PillWasDragged then self._PillWasDragged = false; return end
        self:SetVisible(true)
    end)
    self.PopupLayer = create("Frame", {
        Name = "PopupLayer", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        Visible = false, ZIndex = 60,
    }, screen)
    local dismiss = create("TextButton", {Name = "Dismiss", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 61}, self.PopupLayer)
    connect(self, dismiss.Activated, function() self:_closePopup() end)
    self.ToastLayer = create("Frame", {Name = "Notifications", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 80}, screen)

    connect(self, UserInputService.InputBegan, function(input, processed)
        if processed or UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == self.PanicKey then self:Unload(); return end
        if self._Capturing then
            local control = self._Capturing
            self._Capturing = nil
            if input.KeyCode ~= Enum.KeyCode.Escape and input.KeyCode ~= self.PanicKey and input.KeyCode ~= self.Keybind then
                if input.KeyCode ~= Enum.KeyCode.Unknown then control.Set(input.KeyCode) end
            end
            control._Refresh()
            return
        end
        if input.KeyCode == self.Keybind then self:Toggle()
        elseif input.KeyCode == Enum.KeyCode.Escape and self._Popup then self:_closePopup() end
    end)

    local cameraConnection
    local function bindCamera()
        disconnect(cameraConnection)
        local camera = workspace.CurrentCamera
        if camera then cameraConnection = connect(self, camera:GetPropertyChangedSignal("ViewportSize"), function() self:_layout() end) end
        self:_layout()
    end
    connect(self, workspace:GetPropertyChangedSignal("CurrentCamera"), bindCamera)
    bindCamera()
    self:_updateDock()

    local started = os.clock()
    connect(self, RunService.Heartbeat, function()
        if self._Popup then self:_placePopup() end
        if self.Visible and self.Animations and self._MarbleLoop then
            local frame = math.floor(((os.clock() - started) % 8) * 8)
            if frame ~= self._MarbleFrame then
                self._MarbleFrame = frame
                self.Marble.ImageRectOffset = Vector2.new(1 + (frame % 4) * 560, 1 + math.floor(frame / 4) * 52)
            end
        elseif self._MarbleLoop then self.Marble.ImageRectOffset = Vector2.new(1, 1) end
    end)
    local assetTask
    assetTask = task.defer(function()
        loadAssets()
        self._Tasks[assetTask] = nil
        if self._Destroyed then return end
        for object, weight in pairs(self._Text) do if object.Parent then object.FontFace = Fonts[weight] end end
        for object, name in pairs(self._Icons) do
            if object.Parent and Fonts.Icon then object.FontFace = Fonts.Icon; object.Text = Icons[name] or Icons.folder end
        end
        self:_layout()
        if AssetURLs["marble-loop.png"] then
            self._MarbleLoop = true
            self.Marble.Image = AssetURLs["marble-loop.png"]
            self.Marble.ImageRectSize = Vector2.new(558, 50)
            self.Marble.ImageRectOffset = Vector2.new(1, 1)
        elseif AssetURLs["marble.png"] then self.Marble.Image = AssetURLs["marble.png"] end
    end)
    self._Tasks[assetTask] = true
    return self
end

function UI:OnUnload(callback)
    if type(callback) == "function" then table.insert(self.UnloadHooks, callback) end
end

function UI:Unload()
    if self._Destroyed then return end
    self._Destroyed = true
    self.Visible = false
    self:_closePopup()
    local hooks = self.UnloadHooks
    self.UnloadHooks = {}
    for _, hook in ipairs(hooks) do pcall(hook) end
    for _, connection in ipairs(self.Connections) do disconnect(connection) end
    self.Connections = {}
    for _, connections in pairs(self._Scoped) do for _, connection in ipairs(connections) do disconnect(connection) end end
    self._Scoped = {}
    for _, animation in pairs(self._Tweens) do pcall(function() animation:Cancel() end) end
    self._Tweens = {}
    for handle in pairs(self._Tasks) do pcall(task.cancel, handle) end
    for object in pairs(self._Measurements) do self:_forgetMeasurement(object) end
    self._Tasks = {}
    if self._AutoSaveTask then pcall(task.cancel, self._AutoSaveTask); self._AutoSaveTask = nil end
    if self.ScreenGui then self.ScreenGui:Destroy(); self.ScreenGui = nil end
    if env._PotassiumUIInstance == self then env._PotassiumUIInstance = nil end
    if env._LiquidGlassUIInstance == self then env._LiquidGlassUIInstance = nil end
    self._Text, self._Icons, self.Flags, self.Tabs, self._Toasts, self._DockChips = {}, {}, {}, {}, {}, {}
end
UI.Destroy = UI.Unload

local function configName(value)
    local name = tostring(value or "default")
    if #name < 1 or #name > 80 or name:find("[^%w_%-]") then return nil end
    return name
end

function UI:_configDirectory()
    local folder = configName(self.ConfigFolder)
    if not folder or type(makefolder) ~= "function" then return nil end
    local path = "potassium_hub/configs/" .. folder
    local ok = pcall(function()
        for _, directory in ipairs({"potassium_hub", "potassium_hub/configs", path}) do
            if type(isfolder) ~= "function" or not isfolder(directory) then makefolder(directory) end
        end
    end)
    return ok and path or nil
end

local function serialize(value)
    if typeof(value) == "EnumItem" then return value.Name end
    if typeof(value) == "Color3" then return {__type = "Color3", r = value.R, g = value.G, b = value.B} end
    return value
end

function UI:SaveConfig(name)
    name = configName(name)
    local directory = self:_configDirectory()
    if self._Destroyed or not name or not directory or type(writefile) ~= "function" then return false end
    local data = {}
    for flag, entry in pairs(self.Flags) do data[flag] = serialize(entry.Get()) end
    local ok, message = pcall(function() writefile(directory .. "/" .. name .. ".json", HttpService:JSONEncode(data)) end)
    if ok then self:Notify("Configuration saved", name, 2) else self:Notify("Save failed", tostring(message), 3) end
    return ok
end

function UI:LoadConfig(name)
    name = configName(name)
    local directory = self:_configDirectory()
    if self._Destroyed or not name or not directory or type(readfile) ~= "function" then return false end
    local path = directory .. "/" .. name .. ".json"
    if type(isfile) == "function" and not isfile(path) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(data) ~= "table" then return false end
    for flag, value in pairs(data) do
        local entry = self.Flags[flag]
        if entry then
            if type(value) == "table" and value.__type == "Color3" then
                if finite(value.r) and finite(value.g) and finite(value.b) then value = Color3.new(value.r, value.g, value.b) else value = nil end
            end
            if value ~= nil then pcall(entry.SetExact or entry.Set, value) end
        end
    end
    self:Notify("Configuration loaded", name, 2)
    return true
end

function UI:AutoSave(enabled, interval)
    if self._AutoSaveTask then pcall(task.cancel, self._AutoSaveTask); self._AutoSaveTask = nil end
    if not enabled or self._Destroyed then return end
    interval = finite(interval) and math.max(1, interval) or 10
    self._AutoSaveTask = task.spawn(function()
        while not self._Destroyed do
            task.wait(interval)
            if not self._Destroyed then self:SaveConfig("autosave") end
        end
    end)
end

local function tabIcon(name)
    local lower = name:lower()
    if lower:find("combat") or lower:find("aim") then return "combat" end
    if lower:find("visual") or lower:find("esp") then return "visuals" end
    if lower:find("mov") or lower:find("fly") then return "movement" end
    if lower:find("config") or lower:find("setting") or lower:find("util") then return "settings" end
    if lower:find("weapon") or lower:find("auto") then return "weapons" end
    return "folder"
end

function UI:CreateTab(name, _iconText)
    local tab = setmetatable({Name = readable(name), Hub = self, Sections = {}}, Tab)
    local index = #self.Tabs
    tab.RailBtn = button(self, self.Rail, "Tab_" .. tab.Name, nil, 108, 32)
    tab.RailBtn.Position = UDim2.fromOffset(2 + index * 112, 1)
    tab.RailBtn.BackgroundTransparency = 1
    tab.Icon = icon(self, tab.RailBtn, tabIcon(tab.Name), 15)
    tab.Icon.Size = UDim2.fromOffset(18, 32)
    tab.Icon.Position = UDim2.fromOffset(9, 0)
    tab.Label = label(self, tab.RailBtn, tab.Name, 12, Theme.OnSurfaceVariant)
    tab.Label.Position = UDim2.fromOffset(32, 0)
    tab.Label.Size = UDim2.new(1, -37, 1, 0)
    tab.ActivePill = outline(tab.RailBtn, Theme.Primary, 0.78)
    tab.ActivePill.Enabled = false
    tab.Page = create("ScrollingFrame", {
        Name = "Page_" .. tab.Name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Outline,
        ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.fromOffset(0, 0),
        Visible = false, ZIndex = self.Viewport.ZIndex + 1,
    }, self.Viewport)
    connect(self, tab.RailBtn.Activated, function() tab:Select() end)
    connect(self, tab.Page:GetPropertyChangedSignal("CanvasPosition"), function() self:_closePopup() end)
    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then tab:Select() end
    self:_layout()
    return tab
end

function Tab:Select()
    local hub = self.Hub
    if hub._Destroyed then return end
    hub:_closePopup()
    for _, other in ipairs(hub.Tabs) do
        local selected = other == self
        other.Page.Visible = selected
        other.ActivePill.Enabled = selected
        tween(hub, other.RailBtn, {BackgroundTransparency = selected and 0.18 or 1})
        other.Label.TextColor3 = selected and Theme.OnSurface or Theme.OnSurfaceVariant
        other.Icon.TextColor3 = selected and Theme.OnSurface or Theme.OnSurfaceVariant
    end
    hub.ActiveTab = self
    hub.TitleLabel.Text = hub.Title .. "  /  " .. self.Name
    local index = table.find(hub.Tabs, self) or 1
    hub.Rail.CanvasPosition = Vector2.new(math.max(0, (index - 1) * 112 - 100), 0)
end

function Tab:AddSection(text)
    local hub = self.Hub
    local section = {Rows = {}}
    section.Frame = card(hub, self.Page, "Section_" .. tostring(text), 16)
    section.Title = label(hub, section.Frame, text, 14, Theme.OnSurface, "Semibold")
    section.Title.Position = UDim2.fromOffset(16, 11)
    section.Title.Size = UDim2.new(1, -32, 0, 24)
    table.insert(self.Sections, section)
    self.CurrentSection = section
    hub:_layoutPage(self)
    return section.Title
end

local function row(tab, kind, text, height, reserve, options)
    local hub = tab.Hub
    if not tab.CurrentSection then tab:AddSection(tab.Name) end
    local object = setmetatable({Kind = kind, Hub = hub, Tab = tab, Height = height, Reserve = reserve or 0}, Control)
    object.Frame = create("Frame", {Name = kind .. "_" .. tostring(text), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = tab.Page.ZIndex + 2}, tab.CurrentSection.Frame)
    object.Caption = label(hub, object.Frame, text, 13, Theme.OnSurfaceVariant)
    object.Caption.TextWrapped = true
    object.Caption.TextTruncate = Enum.TextTruncate.None
    for _, property in ipairs({"Text", "FontFace", "TextSize"}) do
        connect(hub, object.Caption:GetPropertyChangedSignal(property), function() hub:_layoutPage(tab) end)
    end
    if options and options.Description and options.Description ~= "" then
        object.Description = label(hub, object.Frame, options.Description, 11.5, Theme.Muted, "Regular")
        object.Description.TextWrapped = true
        object.Description.TextTruncate = Enum.TextTruncate.None
        for _, property in ipairs({"Text", "FontFace", "TextSize"}) do
            connect(hub, object.Description:GetPropertyChangedSignal(property), function() hub:_layoutPage(tab) end)
        end
    end
    table.insert(tab.CurrentSection.Rows, object)
    if kind ~= "slider" then hub:_layoutPage(tab) end
    return object
end

function Tab:AddLabel(text)
    local object = row(self, "label", text, 32, 0)
    return object.Caption
end

function Tab:AddParagraph(title, body)
    local object = row(self, "paragraph", title, 60, 0, {Description = body})
    object.Caption.TextColor3 = Theme.OnSurface
    return object.Caption
end

function Tab:AddButton(text, callback)
    local object = row(self, "button", "", 40, 0)
    object.Caption.Visible = false
    local control = button(self.Hub, object.Frame, "Action", text, 200, 30)
    control.Size = UDim2.new(1, 0, 0, 30)
    control.Position = UDim2.fromOffset(0, 5)
    connect(self.Hub, control.Activated, function() self.Hub:_call(callback) end)
    return control
end

function Tab:AddToggle(text, default, callback, flag, options)
    local hub = self.Hub
    local object = row(self, "toggle", text, 40, 58, options)
    local state = default == true
    local track = button(hub, object.Frame, "Toggle", nil, 38, 22)
    track.Position = UDim2.new(1, -38, 0.5, -11)
    local knob = create("Frame", {Name = "Thumb", BorderSizePixel = 0, Size = UDim2.fromOffset(16, 16), ZIndex = track.ZIndex + 1}, track)
    round(knob, 8)
    local function refresh()
        track:SetAttribute("IdleColor", state and Theme.Primary or Theme.SurfaceContainer)
        tween(hub, track, {BackgroundColor3 = state and Theme.Primary or Theme.SurfaceContainer})
        tween(hub, knob, {Position = UDim2.fromOffset(state and 19 or 3, 3), BackgroundColor3 = state and Theme.OnPrimary or Theme.Muted})
        object.Caption.TextColor3 = state and Theme.OnSurface or Theme.OnSurfaceVariant
        if object._Chip and object._Chip.Parent then
            object._Chip.State.BackgroundColor3 = state and Theme.Primary or Theme.Muted
            object._Chip.Caption.TextColor3 = state and Theme.OnSurface or Theme.Muted
        end
    end
    object.Get = function() return state end
    object.Set = function(value)
        if hub._Destroyed or type(value) ~= "boolean" then return end
        state = value
        refresh()
        hub:_call(callback, state)
    end
    local hit = create("TextButton", {Name = "LabelHit", Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, -48, 1, 0), ZIndex = object.Frame.ZIndex + 2}, object.Frame)
    connect(hub, track.Activated, function() object.Set(not state) end)
    connect(hub, hit.Activated, function() object.Set(not state) end)
    object.ShortLabel = options and options.ShortLabel
    refresh()
    remember(hub, flag, object, options)
    return object
end

function Tab:AddSlider(text, minimum, maximum, default, callback, flag, options)
    options = options or {}
    assert(finite(minimum) and finite(maximum) and maximum > minimum, "Slider range must be finite and increasing")
    local hub = self.Hub
    local step = finite(options.Step) and options.Step > 0 and options.Step or ((minimum % 1 ~= 0 or maximum % 1 ~= 0 or (finite(default) and default % 1 ~= 0)) and 0.01 or 1)
    local decimals = math.clamp(math.ceil(-math.log10(step)), 0, 5)
    local numberFormat = string.format("%%.%df", decimals)
    local value = math.clamp(finite(default) and default or minimum, minimum, maximum)
    local object = row(self, "slider", text, 65, 96, options)
    local number = label(hub, object.Frame, "", 12, Theme.Muted, "Regular")
    number.TextXAlignment = Enum.TextXAlignment.Right
    number.Size = UDim2.new(0, 85, 0, 22)
    number.Position = UDim2.new(1, -85, 0, 0)
    local track = create("Frame", {Name = "Track", Size = UDim2.new(1, -10, 0, 5), Position = UDim2.new(0, 5, 1, -13), BackgroundColor3 = Theme.Outline, BorderSizePixel = 0, ZIndex = object.Frame.ZIndex + 1}, object.Frame)
    round(track, 3)
    object.Track = track
    local fill = create("Frame", {Name = "Fill", BackgroundColor3 = Theme.Primary, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = track.ZIndex + 1}, track)
    round(fill, 3)
    local knob = create("Frame", {Name = "Thumb", BackgroundColor3 = Theme.Primary, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(13, 13), ZIndex = fill.ZIndex + 1}, track)
    round(knob, 7)
    local hit = create("TextButton", {Name = "SliderHit", Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 1, -26), ZIndex = knob.ZIndex + 1}, object.Frame)
    object.HitArea = hit
    local function refresh()
        local percent = (value - minimum) / (maximum - minimum)
        number.Text = string.format(numberFormat, value) .. (options.Suffix or "")
        fill.Size = UDim2.fromScale(percent, 1)
        knob.Position = UDim2.fromScale(percent, 0.5)
    end
    object.Get = function() return value end
    local function assign(nextValue, snap)
        if hub._Destroyed or not finite(nextValue) then return end
        if nextValue <= minimum then value = minimum
        elseif nextValue >= maximum then value = maximum
        elseif snap then value = math.clamp(minimum + math.round((nextValue - minimum) / step) * step, minimum, maximum)
        else value = nextValue end
        refresh()
        hub:_call(callback, value)
    end
    object.Set = function(nextValue) assign(nextValue, true) end
    object.SetExact = function(nextValue) assign(nextValue, false) end
    local dragging
    local function update(input)
        if track.AbsoluteSize.X <= 0 then return end
        local percent = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        object.Set(minimum + (maximum - minimum) * percent)
    end
    connect(hub, hit.InputBegan, function(input) if pointer(input) then dragging = input; update(input) end end)
    connect(hub, UserInputService.InputChanged, function(input)
        if not dragging then return end
        if dragging.UserInputType == Enum.UserInputType.Touch and input ~= dragging then return end
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement then update(input) end
    end)
    connect(hub, UserInputService.InputEnded, function(input)
        if released(dragging, input) then dragging = nil end
    end)
    connect(hub, hit.InputBegan, function(input)
        if input.KeyCode == Enum.KeyCode.Left then object.Set(value - step)
        elseif input.KeyCode == Enum.KeyCode.Right then object.Set(value + step) end
    end)
    refresh()
    remember(hub, flag, object, options)
    hub:_layoutPage(self)
    return object
end

function Tab:AddDropdown(text, choices, default, callback, flag)
    local hub = self.Hub
    choices = table.clone(choices or {})
    local object = row(self, "dropdown", text, 42, 145)
    local current = default ~= nil and default or choices[1]
    local field = button(hub, object.Frame, "Dropdown", tostring(current or "Choose"), 132, 26)
    field.Position = UDim2.new(1, -132, 0.5, -13)
    object.Get = function() return current end
    object.Set = function(value)
        if hub._Destroyed or not table.find(choices, value) then return end
        current = value
        field.Caption.Text = tostring(value)
        hub:_call(callback, value)
    end
    object.SetOptions = function(values)
        local previous = current
        choices = table.clone(values or {})
        if not table.find(choices, current) then current = choices[1]; field.Caption.Text = tostring(current or "Choose") end
        hub:_closePopup()
        if current ~= previous then hub:_call(callback, current) end
    end
    connect(hub, field.Activated, function()
        if hub._Popup and hub._Popup.Anchor == field then hub:_closePopup(); return end
        if #choices == 0 then return end
        local frame = hub:_popup(field, 220, math.min(300, #choices * 32 + 12))
        local scroll = create("ScrollingFrame", {
            Name = "Options", BackgroundTransparency = 1, BorderSizePixel = 0,
            Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ScrollBarThickness = 3,
            ScrollBarImageColor3 = Theme.Muted, ScrollingDirection = Enum.ScrollingDirection.Y,
            CanvasSize = UDim2.fromOffset(0, #choices * 32), ZIndex = frame.ZIndex + 1,
        }, frame)
        for index, choice in ipairs(choices) do
            local option = button(hub, scroll, "Option_" .. index, tostring(choice), 200, 30)
            option.Position = UDim2.fromOffset(0, (index - 1) * 32)
            option.Size = UDim2.new(1, -4, 0, 30)
            if choice == current then option.BackgroundColor3 = Theme.SurfaceHigh end
            connect(hub, option.Activated, function() object.Set(choice); hub:_closePopup() end, frame)
        end
    end)
    remember(hub, flag, object)
    return object
end

function Tab:AddInput(text, default, callback, flag)
    local hub = self.Hub
    local object = row(self, "input", text, 44, 156)
    local value = tostring(default or "")
    local field = create("TextBox", {
        Name = "Input", ClearTextOnFocus = false, Size = UDim2.fromOffset(142, 28),
        Position = UDim2.new(1, -142, 0.5, -14), BackgroundColor3 = Theme.SurfaceContainer,
        BorderSizePixel = 0, Text = value, TextColor3 = Theme.OnSurface, FontFace = Fonts.Regular,
        TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = object.Frame.ZIndex + 2,
    }, object.Frame)
    round(field, 7)
    object.Get = function() return value end
    object.Set = function(nextValue)
        if hub._Destroyed or type(nextValue) ~= "string" then return end
        value = nextValue:sub(1, 256)
        field.Text = value
        hub:_call(callback, value)
    end
    connect(hub, field.FocusLost, function() object.Set(field.Text) end)
    hub._Text[field] = "Regular"
    remember(hub, flag, object)
    return object
end

function Tab:AddKeybind(text, default, callback, flag)
    local hub = self.Hub
    local object = row(self, "keybind", text, 42, 132)
    local value = keyCode(default) or Enum.KeyCode.Unknown
    local field = button(hub, object.Frame, "Keybind", value.Name, 118, 26)
    field.Position = UDim2.new(1, -118, 0.5, -13)
    object.Get = function() return value end
    object._Refresh = function() field.Caption.Text = value.Name end
    object.Set = function(nextValue)
        local nextKey = keyCode(nextValue)
        if hub._Destroyed or not nextKey or nextKey == hub.PanicKey or nextKey == hub.Keybind then return end
        value = nextKey
        object._Refresh()
        hub:_call(callback, value)
    end
    connect(hub, field.Activated, function()
        hub:_closePopup()
        if hub._Capturing then hub._Capturing._Refresh() end
        hub._Capturing = object
        field.Caption.Text = "Press a key..."
    end)
    remember(hub, flag, object)
    return object
end

function Tab:AddColorPicker(text, default, callback, flag)
    local hub = self.Hub
    local object = row(self, "color", text, 42, 52)
    local value = typeof(default) == "Color3" and default or Theme.Primary
    local field = button(hub, object.Frame, "Color", nil, 30, 18)
    field.Position = UDim2.new(1, -30, 0.5, -9)
    field.BackgroundColor3 = value
    field:SetAttribute("IdleColor", value)
    object.Get = function() return value end
    object.Set = function(nextValue)
        if hub._Destroyed or typeof(nextValue) ~= "Color3" then return end
        value = nextValue
        field.BackgroundColor3 = value
        field:SetAttribute("IdleColor", value)
        if object._Refresh then object._Refresh() end
        hub:_call(callback, value)
    end
    connect(hub, field.Activated, function()
        if hub._Popup and hub._Popup.Anchor == field then hub:_closePopup(); return end
        local frame = hub:_popup(field, 244, 216)
        local content = create("ScrollingFrame", {
            Name = "PickerContent", BackgroundTransparency = 1, BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.fromOffset(0, 216),
            ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3,
            ScrollBarImageColor3 = Theme.Muted, ZIndex = frame.ZIndex + 1,
        }, frame)
        local title = label(hub, content, text, 13, Theme.OnSurface, "Semibold")
        title.Size = UDim2.new(1, -24, 0, 28)
        title.Position = UDim2.fromOffset(12, 7)
        local channels = {}
        for index, name in ipairs({"Red", "Green", "Blue"}) do
            local number = label(hub, content, "", 12, Theme.OnSurfaceVariant)
            number.Position = UDim2.fromOffset(12, 34 + (index - 1) * 44)
            number.Size = UDim2.new(1, -24, 0, 22)
            local bar = button(hub, content, "Channel_" .. index, nil, 220, 16)
            bar.Position = UDim2.fromOffset(12, 60 + (index - 1) * 44)
            bar.Size = UDim2.new(1, -24, 0, 10)
            local fill = create("Frame", {Name = "Fill", BackgroundColor3 = Theme.Primary, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = bar.ZIndex + 1}, bar)
            round(fill, 5)
            channels[index] = {Label = number, Fill = fill, Name = name}
            local held
            local function setChannel(input)
                local channel = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
                local rgb = {value.R, value.G, value.B}
                rgb[index] = channel
                object.Set(Color3.new(rgb[1], rgb[2], rgb[3]))
            end
            connect(hub, bar.InputBegan, function(input) if pointer(input) then held = input; setChannel(input) end end, frame)
            connect(hub, UserInputService.InputChanged, function(input)
                if held and hub._Popup and hub._Popup.Frame == frame and (input == held or (held.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType == Enum.UserInputType.MouseMovement)) then setChannel(input) end
            end, frame)
            connect(hub, UserInputService.InputEnded, function(input) if released(held, input) then held = nil end end, frame)
        end
        local hex = create("TextBox", {
            Name = "Hex", Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 178),
            BackgroundColor3 = Theme.SurfaceContainer, BorderSizePixel = 0, Text = "", ClearTextOnFocus = false,
            FontFace = Fonts.Mono, TextSize = 12, TextColor3 = Theme.OnSurface, ZIndex = frame.ZIndex + 2,
        }, content)
        round(hex, 6)
        object._Refresh = function()
            if not frame.Parent then object._Refresh = nil; return end
            for index, channel in ipairs(channels) do
                local component = ({value.R, value.G, value.B})[index]
                channel.Fill.Size = UDim2.fromScale(component, 1)
                channel.Label.Text = channel.Name .. "   " .. tostring(math.round(component * 255))
            end
            hex.Text = "#" .. value:ToHex()
        end
        connect(hub, hex.FocusLost, function()
            local digits = hex.Text:gsub("#", "")
            if #digits == 6 and digits:match("^%x+$") then object.Set(Color3.fromHex(digits)) else object._Refresh() end
        end, frame)
        object._Refresh()
    end)
    remember(hub, flag, object)
    return object
end

function UI:_layoutToasts()
    local viewport = self:_viewportSize()
    local bottom = 20
    for index = #self._Toasts, 1, -1 do
        local toast = self._Toasts[index]
        toast.Size = UDim2.fromOffset(math.min(310, viewport.X - 32), 64)
        toast.Position = UDim2.new(1, -16, 1, -bottom)
        bottom += 74
    end
end

function UI:Notify(title, message, duration)
    if self._Destroyed then return end
    if #self._Toasts >= 3 then self:_dispose(table.remove(self._Toasts, 1)) end
    local toast = card(self, self.ToastLayer, "Notification", 12)
    toast.AnchorPoint = Vector2.new(1, 1)
    local heading = label(self, toast, title, 12, Theme.OnSurface, "Semibold")
    heading.Position = UDim2.fromOffset(14, 8)
    heading.Size = UDim2.new(1, -28, 0, 20)
    local detail = label(self, toast, message, 11.5, Theme.OnSurfaceVariant, "Regular")
    detail.Position = UDim2.fromOffset(14, 30)
    detail.Size = UDim2.new(1, -28, 0, 28)
    detail.TextWrapped = true
    table.insert(self._Toasts, toast)
    self:_layoutToasts()
    self:_later(duration or 3, function()
        local index = table.find(self._Toasts, toast)
        if index then table.remove(self._Toasts, index); self:_dispose(toast); self:_layoutToasts() end
    end)
end

return UI
