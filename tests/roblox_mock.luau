-- Deterministic subset of Roblox used by the shared UI; no game scripts or HTTP.
local Mock = {}
local nativeTypeof = typeof
local nativeLoadstring = loadstring

local function tagged(kind, value, methods)
    methods = methods or {}
    methods.__type = kind
    return setmetatable(value, methods)
end

local function valueType(value)
    local metadata = type(value) == "table" and getmetatable(value)
    return metadata and metadata.__type or nativeTypeof(value)
end

local Vector2 = {}
local vector2Meta = {}
function Vector2.new(x, y)
    return tagged("Vector2", { X = x or 0, Y = y or 0 }, vector2Meta)
end
vector2Meta.__index = function(value, key)
    if key == "Magnitude" then return math.sqrt(value.X ^ 2 + value.Y ^ 2) end
    if key == "Unit" then return value / math.max(value.Magnitude, 1e-12) end
    if key == "Lerp" then return function(a, b, t) return a + (b - a) * t end end
    return Vector2[key]
end
vector2Meta.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
vector2Meta.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
vector2Meta.__mul = function(a, b)
    if type(a) == "number" then return Vector2.new(a * b.X, a * b.Y) end
    return Vector2.new(a.X * b, a.Y * b)
end
vector2Meta.__div = function(a, b) return Vector2.new(a.X / b, a.Y / b) end
vector2Meta.__unm = function(a) return Vector2.new(-a.X, -a.Y) end
vector2Meta.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
Vector2.zero = Vector2.new(0, 0)
Vector2.one = Vector2.new(1, 1)

local Vector3 = {}
local vector3Meta = {}
function Vector3.new(x, y, z)
    return tagged("Vector3", { X = x or 0, Y = y or 0, Z = z or 0 }, vector3Meta)
end
vector3Meta.__index = function(value, key)
    if key == "Magnitude" then return math.sqrt(value.X ^ 2 + value.Y ^ 2 + value.Z ^ 2) end
    return Vector3[key]
end
vector3Meta.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vector3Meta.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vector3Meta.__mul = function(a, b) return Vector3.new(a.X * b, a.Y * b, a.Z * b) end
vector3Meta.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end

local UDim = {}
local udimMeta = {}
function UDim.new(scale, offset)
    return tagged("UDim", { Scale = scale or 0, Offset = offset or 0 }, udimMeta)
end
udimMeta.__eq = function(a, b) return a.Scale == b.Scale and a.Offset == b.Offset end
udimMeta.__add = function(a, b) return UDim.new(a.Scale + b.Scale, a.Offset + b.Offset) end
udimMeta.__sub = function(a, b) return UDim.new(a.Scale - b.Scale, a.Offset - b.Offset) end

local UDim2 = {}
local udim2Meta = {}
function UDim2.new(xs, xo, ys, yo)
    if valueType(xs) == "UDim" then
        return tagged("UDim2", { X = xs, Y = xo }, udim2Meta)
    end
    return tagged("UDim2", { X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, udim2Meta)
end
function UDim2.fromOffset(x, y) return UDim2.new(0, x, 0, y) end
function UDim2.fromScale(x, y) return UDim2.new(x, 0, y, 0) end
udim2Meta.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
udim2Meta.__add = function(a, b) return UDim2.new(a.X + b.X, a.Y + b.Y) end
udim2Meta.__sub = function(a, b) return UDim2.new(a.X - b.X, a.Y - b.Y) end
udim2Meta.__index = {
    Lerp = function(a, b, t)
        return UDim2.new(
            a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t,
            a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t
        )
    end,
}

local Color3 = {}
local colorMeta = { __index = Color3 }
function Color3.new(r, g, b)
    return tagged("Color3", { R = r or 0, G = g or 0, B = b or 0 }, colorMeta)
end
function Color3.fromRGB(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end
function Color3.fromHSV(h, s, v)
    local sector = (h % 1) * 6
    local i, f = math.floor(sector), sector % 1
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local colors = { { v, t, p }, { q, v, p }, { p, v, t }, { p, q, v }, { t, p, v }, { v, p, q } }
    return Color3.new(table.unpack(colors[i + 1]))
end
function Color3.fromHex(hex)
    hex = hex:gsub("^#", "")
    if #hex == 3 then hex = hex:gsub(".", "%0%0") end
    assert(#hex == 6 and hex:match("^%x+$"), "invalid color hex")
    return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end
function Color3:ToHex()
    return string.format("%02X%02X%02X", math.floor(self.R * 255 + 0.5), math.floor(self.G * 255 + 0.5), math.floor(self.B * 255 + 0.5))
end
function Color3:ToHSV()
    local maximum, minimum = math.max(self.R, self.G, self.B), math.min(self.R, self.G, self.B)
    local delta, h = maximum - minimum, 0
    if delta > 0 then
        if maximum == self.R then h = ((self.G - self.B) / delta) % 6
        elseif maximum == self.G then h = (self.B - self.R) / delta + 2
        else h = (self.R - self.G) / delta + 4 end
        h /= 6
    end
    return h, maximum == 0 and 0 or delta / maximum, maximum
end
Color3.toHSV = Color3.ToHSV
function Color3:Lerp(other, t)
    return Color3.new(self.R + (other.R - self.R) * t, self.G + (other.G - self.G) * t, self.B + (other.B - self.B) * t)
end
colorMeta.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end

local function createEnum()
    local validKeys = {}
    for letter = string.byte("A"), string.byte("Z") do validKeys[string.char(letter)] = true end
    for number = 1, 24 do validKeys["F" .. number] = true end
    for name in ("Unknown RightControl LeftControl RightShift LeftShift RightAlt LeftAlt End Home Escape Left Right Up Down Space Tab Return Backspace Delete Insert PageUp PageDown CapsLock Zero One Two Three Four Five Six Seven Eight Nine Comma Period Slash Semicolon Quote LeftBracket RightBracket BackSlash Minus Equals Backquote"):gmatch("%S+") do
        validKeys[name] = true
    end
    return setmetatable({}, {
        __index = function(enums, groupName)
            local nextValue = 0
            local group = { Name = groupName }
            setmetatable(group, {
                __index = function(values, name)
                    assert(groupName ~= "KeyCode" or validKeys[name], "invalid KeyCode " .. tostring(name))
                    nextValue += 1
                    local item = tagged("EnumItem", { Name = name, Value = nextValue, EnumType = group }, {
                        __tostring = function() return "Enum." .. groupName .. "." .. name end,
                    })
                    rawset(values, name, item)
                    return item
                end,
                __tostring = function() return "Enum." .. groupName end,
            })
            function group:GetEnumItems()
                local items = {}
                for _, value in pairs(self) do
                    if valueType(value) == "EnumItem" then table.insert(items, value) end
                end
                return items
            end
            rawset(enums, groupName, group)
            return group
        end,
    })
end

local function jsonQuote(text)
    local escapes = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
    return '"' .. text:gsub('[%z\1-\31\\"]', function(char)
        return escapes[char] or string.format("\\u%04x", string.byte(char))
    end) .. '"'
end

local function jsonEncode(value, seen)
    local kind = type(value)
    if kind == "nil" then return "null" end
    if kind == "boolean" then return tostring(value) end
    if kind == "number" then
        assert(value == value and math.abs(value) ~= math.huge, "JSON number must be finite")
        return tostring(value)
    end
    if kind == "string" then return jsonQuote(value) end
    assert(kind == "table" and valueType(value) == "table", "unsupported JSON type " .. tostring(valueType(value)))
    seen = seen or {}
    assert(not seen[value], "cyclic JSON table")
    seen[value] = true
    local array, count = true, 0
    for key in pairs(value) do
        count += 1
        if type(key) ~= "number" or key % 1 ~= 0 or key < 1 then array = false end
    end
    array = array and count > 0 and #value == count
    local parts = {}
    if array then
        for _, item in ipairs(value) do table.insert(parts, jsonEncode(item, seen)) end
    else
        local keys = {}
        for key in pairs(value) do
            assert(type(key) == "string", "JSON object keys must be strings")
            table.insert(keys, key)
        end
        table.sort(keys)
        for _, key in ipairs(keys) do table.insert(parts, jsonQuote(key) .. ":" .. jsonEncode(value[key], seen)) end
    end
    seen[value] = nil
    return (array and "[" or "{") .. table.concat(parts, ",") .. (array and "]" or "}")
end

local function jsonDecode(text)
    assert(type(text) == "string", "JSON source must be a string")
    local index, length = 1, #text
    local function whitespace()
        while index <= length and text:sub(index, index):match("%s") do index += 1 end
    end
    local function parseString()
        assert(text:sub(index, index) == '"', "expected JSON string")
        index += 1
        local output = {}
        local escapes = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
        while index <= length do
            local char = text:sub(index, index)
            index += 1
            if char == '"' then return table.concat(output) end
            if char == "\\" then
                local escape = text:sub(index, index)
                index += 1
                if escape == "u" then
                    local hex = text:sub(index, index + 3)
                    assert(#hex == 4 and hex:match("^%x+$"), "invalid JSON unicode escape")
                    table.insert(output, utf8.char(tonumber(hex, 16)))
                    index += 4
                else
                    assert(escapes[escape], "invalid JSON escape")
                    table.insert(output, escapes[escape])
                end
            else
                assert(string.byte(char) >= 32, "unescaped JSON control character")
                table.insert(output, char)
            end
        end
        error("unterminated JSON string")
    end
    local parseValue
    parseValue = function()
        whitespace()
        local char = text:sub(index, index)
        if char == '"' then return parseString() end
        if char == "{" or char == "[" then
            local array, result = char == "[", {}
            local closing = array and "]" or "}"
            index += 1
            whitespace()
            if text:sub(index, index) == closing then index += 1 return result end
            while true do
                whitespace()
                local key = array and (#result + 1) or parseString()
                if not array then
                    whitespace()
                    assert(text:sub(index, index) == ":", "expected JSON colon")
                    index += 1
                end
                result[key] = parseValue()
                whitespace()
                local delimiter = text:sub(index, index)
                index += 1
                if delimiter == closing then return result end
                assert(delimiter == ",", "expected JSON comma")
            end
        end
        for _, literal in ipairs({ "true", "false", "null" }) do
            if text:sub(index, index + #literal - 1) == literal then
                index += #literal
                if literal == "null" then return nil end
                return literal == "true"
            end
        end
        local number = text:sub(index):match("^%-?%d+%.?%d*[eE]?[+-]?%d*")
        assert(number and tonumber(number), "invalid JSON value at " .. index)
        index += #number
        return tonumber(number)
    end
    local result = parseValue()
    whitespace()
    assert(index > length, "trailing JSON data")
    return result
end

local events = {
    Activated = true, MouseButton1Click = true, MouseButton1Down = true, MouseButton1Up = true,
    MouseButton2Click = true, MouseEnter = true, MouseLeave = true, MouseMoved = true,
    InputBegan = true, InputChanged = true, InputEnded = true, Focused = true, FocusLost = true,
    Changed = true, AncestryChanged = true, ChildAdded = true, ChildRemoved = true,
    DescendantAdded = true, DescendantRemoving = true, Destroying = true,
    Heartbeat = true, RenderStepped = true, Stepped = true, PreRender = true,
    TouchTap = true, TouchStarted = true, TouchMoved = true, TouchEnded = true,
    WindowFocused = true, WindowFocusReleased = true,
}

local guiClasses = { Frame = true, TextLabel = true, TextButton = true, TextBox = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, CanvasGroup = true }
local instanceMethods = {}
local instanceMeta = { __type = "Instance" }

function instanceMethods:GetChildren() return table.clone(self._children) end
function instanceMethods:GetDescendants()
    local output = {}
    local function visit(parent)
        for _, child in ipairs(parent._children) do table.insert(output, child) visit(child) end
    end
    visit(self)
    return output
end
function instanceMethods:IsA(className)
    if className == "Instance" or className == self.ClassName then return true end
    if className == "GuiObject" then return guiClasses[self.ClassName] == true end
    if className == "GuiButton" then return self.ClassName == "TextButton" or self.ClassName == "ImageButton" end
    if className == "LayerCollector" then return self.ClassName == "ScreenGui" end
    if className == "UIComponent" then return self.ClassName:sub(1, 2) == "UI" end
    return false
end
function instanceMethods:FindFirstChild(name, recursive)
    for _, child in ipairs(recursive and self:GetDescendants() or self._children) do
        if child.Name == name then return child end
    end
    return nil
end
function instanceMethods:WaitForChild(name)
    return assert(self:FindFirstChild(name), "mock WaitForChild has no child " .. name)
end
function instanceMethods:FindFirstChildOfClass(className)
    for _, child in ipairs(self._children) do if child.ClassName == className then return child end end
    return nil
end
function instanceMethods:FindFirstChildWhichIsA(className, recursive)
    for _, child in ipairs(recursive and self:GetDescendants() or self._children) do
        if child:IsA(className) then return child end
    end
    return nil
end
function instanceMethods:FindFirstAncestor(name)
    local parent = self.Parent
    while parent do if parent.Name == name then return parent end parent = parent.Parent end
    return nil
end
function instanceMethods:IsDescendantOf(ancestor)
    local parent = self.Parent
    while parent do if parent == ancestor then return true end parent = parent.Parent end
    return false
end
function instanceMethods:GetFullName()
    return self.Parent and (self.Parent:GetFullName() .. "." .. self.Name) or self.Name
end
function instanceMethods:GetPropertyChangedSignal(property)
    if not self._propertySignals[property] then
        self._propertySignals[property] = self._world:signal(self, property)
    end
    return self._propertySignals[property]
end
function instanceMethods:SetAttribute(name, value)
    self._attributes[name] = value
    if self._attributeSignals[name] then self._attributeSignals[name]:Fire() end
end
function instanceMethods:GetAttribute(name) return self._attributes[name] end
function instanceMethods:GetAttributes() return table.clone(self._attributes) end
function instanceMethods:GetAttributeChangedSignal(name)
    if not self._attributeSignals[name] then self._attributeSignals[name] = self._world:signal(self, name) end
    return self._attributeSignals[name]
end
function instanceMethods:ClearAllChildren()
    for _, child in ipairs(self:GetChildren()) do child:Destroy() end
end
function instanceMethods:Destroy()
    if self._destroyed then return end
    self.Destroying:Fire()
    self:ClearAllChildren()
    self.Parent = nil
    rawset(self, "_destroyed", true)
    for _, signals in ipairs({ self._signals, self._propertySignals, self._attributeSignals }) do
        for _, signal in pairs(signals) do signal:DisconnectAll() end
    end
end
function instanceMethods:CaptureFocus()
    self._world.focused = self
    self.Focused:Fire()
end
function instanceMethods:ReleaseFocus(enterPressed)
    if self._world.focused == self then self._world.focused = nil end
    self.FocusLost:Fire(enterPressed == true)
end

local function absoluteSize(instance)
    if instance.ClassName == "ScreenGui" or instance.ClassName == "CoreGui" or instance.ClassName == "PlayerGui" then
        return instance._world.services.Workspace.CurrentCamera.ViewportSize
    end
    local size = instance._props.Size
    if not size then return Vector2.new(0, 0) end
    local parentSize = instance.Parent and absoluteSize(instance.Parent) or Vector2.new(1280, 720)
    return Vector2.new(math.max(0, parentSize.X * size.X.Scale + size.X.Offset), math.max(0, parentSize.Y * size.Y.Scale + size.Y.Offset))
end

instanceMeta.__index = function(instance, key)
    if instanceMethods[key] then return instanceMethods[key] end
    if key == "ClassName" then return instance._class end
    if key == "AbsoluteSize" or key == "AbsoluteWindowSize" then return absoluteSize(instance) end
    if key == "AbsolutePosition" then
        local parent = instance.Parent
        local parentPosition = parent and parent:IsA("GuiObject") and parent.AbsolutePosition or Vector2.zero
        if parent and parent.ClassName == "ScrollingFrame" then parentPosition -= parent.CanvasPosition end
        local parentSize = parent and absoluteSize(parent) or instance._world.viewport
        local position, size, anchor = instance.Position, absoluteSize(instance), instance.AnchorPoint
        return parentPosition + Vector2.new(parentSize.X * position.X.Scale + position.X.Offset - size.X * anchor.X, parentSize.Y * position.Y.Scale + position.Y.Offset - size.Y * anchor.Y)
    end
    if key == "TextBounds" then
        if instance._world.textBounds[instance] then return instance._world.textBounds[instance] end
        return Vector2.new(#instance.Text * instance.TextSize * 0.55, instance.TextSize)
    end
    if key == "AbsoluteContentSize" then
        local size, count = Vector2.zero, 0
        for _, child in ipairs(instance.Parent and instance.Parent:GetChildren() or {}) do
            if child:IsA("GuiObject") and child.Visible then
                local childSize = child.AbsoluteSize
                size = Vector2.new(math.max(size.X, childSize.X), size.Y + childSize.Y)
                count += 1
            end
        end
        return size + Vector2.new(0, math.max(0, count - 1) * instance.Padding.Offset)
    end
    if events[key] then
        if not instance._signals[key] then instance._signals[key] = instance._world:signal(instance, key) end
        return instance._signals[key]
    end
    local property = instance._props[key]
    if property ~= nil then return property end
    for _, child in ipairs(instance._children) do if child.Name == key then return child end end
    return nil
end

instanceMeta.__newindex = function(instance, key, value)
    assert(not instance._destroyed, "cannot write to destroyed " .. instance.Name)
    local old = instance._props[key]
    if old == value then return end
    if key == "Parent" then
        if old then
            local index = table.find(old._children, instance)
            if index then table.remove(old._children, index) end
            old.ChildRemoved:Fire(instance)
        end
        instance._props.Parent = value
        if value then
            assert(not value._destroyed, "cannot parent to destroyed instance")
            table.insert(value._children, instance)
            value.ChildAdded:Fire(instance)
            local ancestor = value
            while ancestor do ancestor.DescendantAdded:Fire(instance) ancestor = ancestor.Parent end
        end
        instance.AncestryChanged:Fire(instance, value)
    else
        instance._props[key] = value
    end
    if instance._propertySignals[key] then instance._propertySignals[key]:Fire() end
    if instance._signals.Changed then instance._signals.Changed:Fire(key) end
end

function Mock.new(options)
    options = options or {}
    local world = setmetatable({
        now = 0, sequence = 0, queue = {}, tasks = {}, connections = {}, instances = {}, services = {},
        files = {}, folders = {}, writes = {}, shared = {}, warnings = {}, requests = {},
        viewport = Vector2.new(options.Width or 1280, options.Height or 800), mouse = Vector2.zero,
        focused = nil, keys = {}, textBounds = {}, cancelled = {}, textMeasurements = {},
    }, { __index = Mock })
    world.Enum = createEnum()
    local function schedule(delay, callback, ...)
        assert(type(callback) == "function" or type(callback) == "thread", "task expects function or coroutine")
        local thread = type(callback) == "thread" and callback or coroutine.create(callback)
        world.sequence += 1
        local record = { thread = thread, at = world.now + math.max(0, delay), sequence = world.sequence, arguments = table.pack(...), cancelled = false }
        world.tasks[thread] = record
        table.insert(world.queue, record)
        return thread
    end
    world.task = {
        spawn = function(callback, ...) return schedule(0, callback, ...) end,
        defer = function(callback, ...) return schedule(0, callback, ...) end,
        delay = function(delay, callback, ...) return schedule(delay, callback, ...) end,
        wait = function(delay) return coroutine.yield("wait", math.max(delay or 1 / 60, 1 / 60)) end,
        cancel = function(thread)
            assert(type(thread) == "thread", "task.cancel expects a thread")
            world.cancelled[thread] = true
            local record = world.tasks[thread]
            if record then record.cancelled = true world.tasks[thread] = nil end
        end,
    }
    world._schedule = schedule
    local function instance(className, parent)
        local object = setmetatable({
            _world = world, _class = className, _children = {}, _signals = {},
            _propertySignals = {}, _attributeSignals = {}, _attributes = {}, _destroyed = false,
            _props = {
                Name = className, Visible = true, Enabled = true, Active = false,
                Size = UDim2.fromOffset(100, 100), Position = UDim2.fromOffset(0, 0), AnchorPoint = Vector2.zero,
                CanvasPosition = Vector2.zero, CanvasSize = UDim2.fromOffset(0, 0),
                Text = "", PlaceholderText = "", TextSize = 14, LayoutOrder = 0, ZIndex = 1,
                Padding = UDim.new(0, 0), Scale = 1, BackgroundTransparency = 0,
                TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
                ImageTransparency = 0, Rotation = 0, AutomaticSize = world.Enum.AutomaticSize.None,
            },
        }, instanceMeta)
        table.insert(world.instances, object)
        if parent then object.Parent = parent end
        return object
    end
    world.Instance = { new = instance }
    for _, name in ipairs({ "CoreGui", "Players", "UserInputService", "RunService", "GuiService", "Workspace", "TextService", "HttpService", "TweenService" }) do
        world.services[name] = instance(name)
    end
    local services = world.services
    local camera = instance("Camera")
    camera.ViewportSize = world.viewport
    services.Workspace.CurrentCamera = camera
    local player = instance("Player", services.Players)
    player.Name, player.DisplayName, player.UserId = "LocalValidator", "Local Validator", 42
    instance("PlayerGui", player)
    services.Players.LocalPlayer = player
    services.UserInputService.TouchEnabled = options.TouchEnabled == true
    services.UserInputService.KeyboardEnabled = true
    services.UserInputService.MouseEnabled = true
    services.UserInputService.GetFocusedTextBox = function() return world.focused end
    services.UserInputService.GetMouseLocation = function() return world.mouse end
    services.UserInputService.IsKeyDown = function(_, key) return world.keys[key] == true end
    services.UserInputService.GetStringForKeyCode = function(_, key) return key.Name end
    services.RunService.IsStudio = function() return false end
    services.RunService.IsClient = function() return true end
    services.GuiService.GetGuiInset = function() return Vector2.new(0, 36), Vector2.zero end
    services.GuiService.IsTenFootInterface = function() return false end
    services.GuiService.MenuIsOpen = false
    services.TextService.GetTextSize = function(_, text, size, _, bounds)
        local width = math.min(#text * size * 0.55, bounds.X)
        return Vector2.new(width, size * math.max(1, math.ceil(#text * size * 0.55 / math.max(1, bounds.X))))
    end
    services.TextService.GetTextBoundsAsync = function(_, parameters)
        assert(parameters.ClassName == "GetTextBoundsParams" and not parameters._destroyed, "text measurement requires live GetTextBoundsParams")
        assert(valueType(parameters.Font) == "Font", "text measurement requires the actual FontFace")
        assert(type(parameters.Size) == "number" and parameters.Size > 0, "text measurement requires a positive font size")
        assert(type(parameters.Width) == "number" and parameters.Width > 0, "text measurement requires a positive width")
        local request = {
            Params = parameters, Text = parameters.Text, Font = parameters.Font,
            Width = parameters.Width, Size = parameters.Size, RichText = parameters.RichText == true,
            Thread = coroutine.running(), Started = world.now, Completed = false,
        }
        table.insert(world.textMeasurements, request)
        local plan = world.measureText and world.measureText(request) or {}
        if plan.Delay and plan.Delay > 0 then world.task.wait(plan.Delay) end
        request.Completed, request.Finished = true, world.now
        if plan.Error then request.Error = plan.Error error(plan.Error) end
        local bounds = plan.Bounds
        if not bounds then
            local lines, widest = 0, 0
            for line in (request.Text .. "\n"):gmatch("(.-)\n") do
                local width = #line * request.Size * 0.55
                widest = math.max(widest, math.min(request.Width, width))
                lines += math.max(1, math.ceil(width / request.Width))
            end
            bounds = Vector2.new(widest, math.max(1, lines) * request.Size)
        end
        request.Bounds = bounds
        return bounds
    end
    services.HttpService.JSONEncode = function(_, value) return jsonEncode(value) end
    services.HttpService.JSONDecode = function(_, value) return jsonDecode(value) end
    services.HttpService.GenerateGUID = function(_, braces)
        world.sequence += 1
        local guid = string.format("00000000-0000-4000-8000-%012d", world.sequence)
        return braces and ("{" .. guid .. "}") or guid
    end
    services.TweenService.Create = function(_, target, info, goals)
        local tween = { Completed = world:signal(nil, "Tween.Completed"), PlaybackState = world.Enum.PlaybackState.Begin }
        function tween:Play()
            assert(not target._destroyed, "cannot tween destroyed instance")
            self.PlaybackState = world.Enum.PlaybackState.Playing
            for key, value in pairs(goals) do target[key] = value end
            self._thread = world.task.delay(info.Time or 0, function()
                self.PlaybackState = world.Enum.PlaybackState.Completed
                self.Completed:Fire(world.Enum.PlaybackState.Completed)
            end)
        end
        function tween:Cancel()
            if self._thread then world.task.cancel(self._thread) end
            self.PlaybackState = world.Enum.PlaybackState.Cancelled
        end
        function tween:Destroy() self:Cancel() self.Completed:DisconnectAll() end
        return tween
    end
    local gameObject = {}
    function gameObject:GetService(name)
        return assert(services[name], "UI requested unsupported service " .. tostring(name))
    end
    function gameObject:HttpGet(url)
        table.insert(world.requests, url)
        error("network is disabled in local UI validation: " .. tostring(url))
    end
    gameObject.PlaceId, gameObject.GameId, gameObject.JobId = 0, 0, "offline-ui-validation"
    gameObject.PlaceId = options.PlaceId or gameObject.PlaceId
    gameObject.GameId = options.GameId or gameObject.GameId
    local environment = setmetatable({
        game = gameObject, workspace = services.Workspace, Enum = world.Enum, Instance = world.Instance,
        UDim = UDim, UDim2 = UDim2, Vector2 = Vector2, Vector3 = Vector3, Color3 = Color3, task = world.task,
        typeof = valueType, tick = function() return world.now end, time = function() return world.now end,
        getgenv = function() return world.shared end, gethui = function() return services.CoreGui end,
        cloneref = function(value) return value end,
        warn = function(...) table.insert(world.warnings, table.concat({ ... }, " ")) end,
        Font = { new = function(family, weight, style) return tagged("Font", { Family = family, Weight = weight, Style = style }) end },
        TweenInfo = { new = function(duration, style, direction, repeats, reverses, delay)
            return tagged("TweenInfo", { Time = duration or 1, EasingStyle = style, EasingDirection = direction, RepeatCount = repeats or 0, Reverses = reverses or false, DelayTime = delay or 0 })
        end },
        Rect = { new = function(x1, y1, x2, y2) return tagged("Rect", { Min = Vector2.new(x1, y1), Max = Vector2.new(x2, y2) }) end },
        ColorSequence = { new = function(...) return tagged("ColorSequence", { Keypoints = { ... } }) end },
        ColorSequenceKeypoint = { new = function(t, value) return tagged("ColorSequenceKeypoint", { Time = t, Value = value }) end },
        NumberSequence = { new = function(...) return tagged("NumberSequence", { Keypoints = { ... } }) end },
        NumberSequenceKeypoint = { new = function(t, value, envelope) return tagged("NumberSequenceKeypoint", { Time = t, Value = value, Envelope = envelope or 0 }) end },
        isfile = function(path) return world.files[path] ~= nil end,
        isfolder = function(path) return world.folders[path] == true end,
        makefolder = function(path) world.folders[path] = true end,
        writefile = function(path, contents)
            assert(type(path) == "string" and type(contents) == "string", "writefile expects strings")
            if options.StrictFolders then
                local directory = path:match("^(.*)/[^/]+$")
                assert(not directory or world.folders[directory], "writefile parent directory is missing: " .. tostring(directory))
            end
            world.files[path] = contents
            table.insert(world.writes, { Path = path, Contents = contents, Time = world.now })
        end,
        readfile = function(path) return assert(world.files[path], "file missing: " .. path) end,
        delfile = function(path) world.files[path] = nil end,
        listfiles = function(directory)
            local paths = {}
            for path in pairs(world.files) do if path:sub(1, #directory) == directory then table.insert(paths, path) end end
            return paths
        end,
        getcustomasset = function(path) return "rbxasset://offline/" .. path end,
    }, { __index = getfenv() })
    environment.os = table.clone(os)
    environment.os.clock = function() return world.now end
    environment.loadstring = function(source, name)
        local chunk, message = nativeLoadstring(source, name)
        if chunk then setfenv(chunk, environment) end
        return chunk, message
    end
    if not options.CustomAssets then environment.getcustomasset = nil end
    environment.shared = world.shared
    world.env = environment
    return world
end

function Mock:signal(owner, name)
    local signal = tagged("RBXScriptSignal", { Owner = owner, Name = name, listeners = {} })
    local world = self
    function signal:Connect(callback)
        assert(type(callback) == "function", "Connect expects a function")
        local connection = tagged("RBXScriptConnection", { Connected = true, Callback = callback, Signal = self })
        function connection:Disconnect() self.Connected = false end
        table.insert(self.listeners, connection)
        table.insert(world.connections, connection)
        return connection
    end
    function signal:Once(callback)
        local connection
        connection = self:Connect(function(...)
            connection:Disconnect()
            callback(...)
        end)
        return connection
    end
    function signal:Fire(...)
        for _, connection in ipairs(table.clone(self.listeners)) do
            if connection.Connected then connection.Callback(...) end
        end
    end
    function signal:DisconnectAll()
        for _, connection in ipairs(self.listeners) do connection:Disconnect() end
    end
    function signal:Wait()
        local thread = coroutine.running()
        self:Once(function(...) world._schedule(0, thread, ...) end)
        return coroutine.yield("signal")
    end
    return signal
end

function Mock:advance(duration)
    local target, iterations = self.now + (duration or 0), 0
    local function drain()
        while true do
            local nextIndex, nextRecord
            for index, record in ipairs(self.queue) do
                if not record.cancelled and record.at <= target and
                    (not nextRecord or record.at < nextRecord.at or (record.at == nextRecord.at and record.sequence < nextRecord.sequence)) then
                    nextIndex, nextRecord = index, record
                end
            end
            if not nextRecord then break end
            table.remove(self.queue, nextIndex)
            self.now = nextRecord.at
            iterations += 1
            assert(iterations <= 10000, "mock scheduler exceeded task limit")
            local success, kind, wait = coroutine.resume(nextRecord.thread, table.unpack(nextRecord.arguments, 1, nextRecord.arguments.n))
            assert(success, "scheduled UI task failed: " .. tostring(kind))
            if coroutine.status(nextRecord.thread) == "dead" then
                self.tasks[nextRecord.thread] = nil
            elseif kind == "wait" then
                nextRecord.at = self.now + wait
                nextRecord.arguments = table.pack(wait)
                self.sequence += 1
                nextRecord.sequence = self.sequence
                table.insert(self.queue, nextRecord)
            elseif kind ~= "signal" then
                error("UI task yielded without task.wait or a signal")
            end
        end
    end
    drain()
    self.now = target
    self.services.RunService.Heartbeat:Fire(duration or 0)
    self.services.RunService.RenderStepped:Fire(duration or 0)
    self.services.RunService.PreRender:Fire(duration or 0)
    self.services.RunService.Stepped:Fire(self.now, duration or 0)
    drain()
    self.now = target
end

function Mock:input(kind, key, x, y)
    return tagged("InputObject", {
        UserInputType = self.Enum.UserInputType[kind or "Keyboard"],
        KeyCode = self.Enum.KeyCode[key or "Unknown"],
        Position = Vector3.new(x or 0, y or 0, 0),
        UserInputState = self.Enum.UserInputState.Begin,
        Changed = self:signal(nil, "InputObject.Changed"),
    })
end

function Mock:press(key, processed)
    local input = self:input("Keyboard", key)
    self.keys[input.KeyCode] = true
    self.services.UserInputService.InputBegan:Fire(input, processed == true)
    self.keys[input.KeyCode] = nil
    input.UserInputState = self.Enum.UserInputState.End
    input.Changed:Fire("UserInputState")
    self.services.UserInputService.InputEnded:Fire(input, processed == true)
    return input
end

function Mock:click(button)
    assert(button and button:IsA("GuiButton"), "click expects a GuiButton")
    assert(not button._destroyed, "cannot click a destroyed button")
    local position, size = button.AbsolutePosition, button.AbsoluteSize
    local input = self:input("MouseButton1", nil, position.X + size.X / 2, position.Y + size.Y / 2)
    self.mouse = Vector2.new(input.Position.X, input.Position.Y)
    button.InputBegan:Fire(input)
    button.MouseButton1Down:Fire(input.Position.X, input.Position.Y)
    button.MouseButton1Up:Fire(input.Position.X, input.Position.Y)
    button.MouseButton1Click:Fire()
    button.Activated:Fire(input, 1)
    input.UserInputState = self.Enum.UserInputState.End
    input.Changed:Fire("UserInputState")
    button.InputEnded:Fire(input)
    self.services.UserInputService.InputEnded:Fire(input, false)
end

function Mock:serviceConnectionCount()
    local count = 0
    for _, connection in ipairs(self.connections) do
        local owner = connection.Signal.Owner
        if connection.Connected and owner and (self.services[owner.ClassName] == owner or owner.ClassName == "Camera") then
            count += 1
        end
    end
    return count
end

function Mock:liveScreens()
    local screens = {}
    for _, instance in ipairs(self.instances) do
        if instance.ClassName == "ScreenGui" and not instance._destroyed and instance.Parent then table.insert(screens, instance) end
    end
    return screens
end

function Mock:resize(width, height)
    self.viewport = Vector2.new(width, height)
    self.services.Workspace.CurrentCamera.ViewportSize = self.viewport
    self:advance(0)
end

function Mock:setTextBounds(instance, width, height)
    assert(instance:IsA("GuiObject"), "text measurement expects a GUI object")
    self.textBounds[instance] = Vector2.new(width, height)
    instance:GetPropertyChangedSignal("TextBounds"):Fire()
end

function Mock:isVisible(instance)
    while instance do
        if instance._destroyed or (instance:IsA("GuiObject") and not instance.Visible) or
            (instance.ClassName == "ScreenGui" and not instance.Enabled) then return false end
        instance = instance.Parent
    end
    return true
end

Mock.Vector2, Mock.Vector3, Mock.UDim2, Mock.Color3 = Vector2, Vector3, UDim2, Color3
Mock.jsonEncode, Mock.jsonDecode = jsonEncode, jsonDecode
return Mock
