-- Executed by tools/check_ui.py using the public native Luau runner.
return function(Mock, loadUI, loadDemo)
    local passed, failed, fixtures = 0, 0, {}

    local function equal(actual, expected, context)
        assert(actual == expected, (context or "unexpected value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end

    local function near(actual, expected, context)
        assert(math.abs(actual - expected) < 1e-6, (context or "unexpected number") .. ": expected " .. expected .. ", got " .. actual)
    end

    local function colorEqual(actual, expected)
        near(actual.R, expected.R, "red")
        near(actual.G, expected.G, "green")
        near(actual.B, expected.B, "blue")
    end

    local function find(root, name)
        return assert(root:FindFirstChild(name, true), "missing instance " .. name .. " under " .. root.Name)
    end

    local function activeConnections(world)
        local count = 0
        for _, connection in ipairs(world.connections) do if connection.Connected then count += 1 end end
        return count
    end

    local function countEntries(map)
        local count = 0
        for _ in pairs(map) do count += 1 end
        return count
    end

    local function measurements(world, text)
        local results = {}
        for _, request in ipairs(world.textMeasurements) do
            if not text or request.Text == text then table.insert(results, request) end
        end
        return results
    end

    local function latestMeasurement(world, text)
        local results = measurements(world, text)
        return assert(results[#results], "missing actual-font measurement for " .. text)
    end

    local function assertMeasurementParamsDestroyed(world)
        for _, instance in ipairs(world.instances) do
            if instance.ClassName == "GetTextBoundsParams" then assert(instance._destroyed, "retained text measurement parameters") end
        end
    end

    -- Voxel Wars defaults and slider ranges, exercised through the shared UI only.
    local offStepPresets = {
        { Label = "Aim Smoothness", Flag = "aimbotSmooth", Minimum = 0.05, Maximum = 1, Default = 0.28, Step = 0.05, Snapped = 0.3 },
        { Label = "JumpPower", Flag = "jumpPower", Minimum = 50, Maximum = 120, Default = 55, Step = 2, Snapped = 56 },
    }

    local function favoriteButtons(hub)
        local chips = {}
        for _, instance in ipairs(hub.Dock:GetChildren()) do
            if instance:IsA("GuiButton") and instance:GetAttribute("Flag") then
                chips[instance:GetAttribute("Flag")] = instance
            end
        end
        return chips
    end

    local function fixture(options, config)
        local world = Mock.new(options)
        local library = loadUI(world.env)
        config = table.clone(config or {})
        config.Title = config.Title or "Offline UI validation"
        config.ConfigFolder = config.ConfigFolder or "UiTests"
        if config.Animations == nil then config.Animations = false end
        local hub = library.new(config)
        table.insert(fixtures, { World = world, Hub = hub })
        return world, hub, library
    end

    local function test(name, callback)
        fixtures = {}
        local success, message = xpcall(callback, debug.traceback)
        for _, record in ipairs(fixtures) do
            local clean, problem = pcall(function()
                local current = record.World.shared._PotassiumUIInstance
                if current and current ~= record.Hub then current:Unload() end
                record.Hub:Unload()
            end)
            if not clean and success then success, message = false, "fixture teardown failed: " .. tostring(problem) end
        end
        if success then
            passed += 1
            print("PASS " .. name)
        else
            failed += 1
            print("FAIL " .. name .. "\n" .. tostring(message))
        end
    end

    test("mock task scheduling defers delays, repeats waits, and cancels tasks", function()
        local world, events = Mock.new(), {}
        world.task.delay(2, function() table.insert(events, "delayed") end)
        local handle = world.task.spawn(function()
            table.insert(events, "started")
            world.task.wait(1)
            table.insert(events, "resumed")
        end)
        equal(#events, 0, "queued tasks must not run in a constructor")
        world:advance(0)
        equal(table.concat(events, ","), "started")
        world:advance(1)
        equal(table.concat(events, ","), "started,resumed")
        world:advance(1)
        equal(table.concat(events, ","), "started,resumed,delayed")
        world.task.cancel(handle)
        handle = world.task.delay(1, function() error("cancelled callback ran") end)
        world.task.cancel(handle)
        world:advance(2)
    end)

    test("mock JSON round trips strings, arrays, booleans and color records", function()
        local source = { Enabled = false, Level = 1.25, Title = "quote \" newline\nslash\\", Items = { "A", "B" }, Color = { __type = "Color3", r = 0.1, g = 0.2, b = 0.3 } }
        local decoded = Mock.jsonDecode(Mock.jsonEncode(source))
        equal(decoded.Enabled, false)
        equal(decoded.Title, source.Title)
        equal(decoded.Items[2], "B")
        equal(decoded.Color.__type, "Color3")
        near(decoded.Color.g, 0.2)
        equal(pcall(Mock.jsonDecode, "{broken"), false)
        equal(pcall(Mock.jsonEncode, Mock.Color3.new(1, 0, 0)), false, "Roblox values require serialization")
    end)

    test("shared module exports and mounts an intact UI before deferred work", function()
        local world, hub, library = fixture()
        assert(type(library.Version) == "string" and type(library.Theme) == "table")
        equal(#world:liveScreens(), 1)
        equal(hub.ScreenGui.ClassName, "ScreenGui")
        assert(hub.ScreenGui.Parent and not hub.ScreenGui._destroyed)
        for _, name in ipairs({ "Main", "Shadow", "MiniPill", "Dock", "Rail", "Navigation", "PopupLayer", "ToastLayer" }) do
            equal(world.env.typeof(hub[name]), "Instance", name)
        end
        assert(type(hub.Flags) == "table" and type(hub.Connections) == "table")
        equal(hub.Visible, true)
        equal(hub.Main.Visible, true)
        equal(hub.MiniPill.Visible, false)
        world:advance(0)
        equal(#world:liveScreens(), 1)
        equal(#world.requests, 0, "asset fallback without getcustomasset should stay offline")
    end)

    test("cursor release modal follows menu visibility and is destroyed during unload", function()
        local world, hub = fixture()
        local modal = find(hub.Main, "CursorRelease")
        equal(modal.ClassName, "TextButton")
        equal(modal.Modal, true)
        assert(world:isVisible(modal), "the open menu must expose a visible modal button")
        world:click(hub.HideButton)
        equal(world:isVisible(modal), false, "a minimized menu must release its modal state")
        world:click(hub.MiniPill)
        equal(world:isVisible(modal), true)
        world:press("RightControl")
        equal(world:isVisible(modal), false)
        world:press("RightControl")
        equal(world:isVisible(modal), true)
        hub:Unload()
        assert(modal._destroyed)
        equal(world:isVisible(modal), false)
    end)

    test("minimized pill resize clamps its actual dimensions and scale-based position", function()
        local world, hub = fixture()
        hub:Minimize()
        hub.MiniPill.Size = Mock.UDim2.fromOffset(224, 48)
        hub.MiniPill.Position = Mock.UDim2.new(1, 900, 1, 900)
        for _, size in ipairs({ { 390, 220 }, { 320, 160 }, { 1024, 768 } }) do
            world:resize(size[1], size[2])
            local position, bounds = hub.MiniPill.AbsolutePosition, hub.MiniPill.AbsoluteSize
            assert(position.X >= 8 and position.Y >= 8, "pill upper and left bounds")
            assert(position.X + bounds.X <= size[1] - 8, "pill right bound must use its actual width")
            assert(position.Y + bounds.Y <= size[2] - 8, "pill bottom bound must use its actual height")
            equal(hub.Visible, false, "resizing must not restore the menu")
        end
        hub.MiniPill.Position = Mock.UDim2.fromOffset(-500, -500)
        world:resize(390, 220)
        equal(hub.MiniPill.AbsolutePosition, Mock.Vector2.new(8, 8))
        world:click(hub.MiniPill)
        equal(hub.Visible, true)
    end)

    test("pill mouse and touch drags suppress release activation and preserve the next tap", function()
        local world, hub = fixture({ TouchEnabled = true })
        for _, kind in ipairs({ "MouseButton1", "Touch" }) do
            hub:Minimize()
            local pill, held = hub.MiniPill, world:input(kind, nil, 40, 80)
            local prior = pill.Position
            pill.InputBegan:Fire(held)
            local changed
            if kind == "Touch" then
                held.Position = Mock.Vector3.new(70, 100, 0)
                changed = held
            else changed = world:input("MouseMovement", nil, 70, 100) end
            world.services.UserInputService.InputChanged:Fire(changed)
            assert(pill.Position ~= prior, "drag must move the pill")
            world.services.UserInputService.InputEnded:Fire(held)
            pill.Activated:Fire(held, 1)
            equal(hub.Visible, false, "drag release must not restore the menu")
            equal(pill.Visible, true)
            world:click(pill)
            equal(hub.Visible, true, "a fresh tap must restore after a drag")
        end
        hub:Minimize()
        local held = world:input("MouseButton1", nil, 40, 80)
        hub.MiniPill.InputBegan:Fire(held)
        world.services.UserInputService.InputChanged:Fire(world:input("MouseMovement", nil, 43, 82))
        world.services.UserInputService.InputEnded:Fire(held)
        hub.MiniPill.Activated:Fire(held, 1)
        equal(hub.Visible, true, "small pointer jitter must remain a tap")
    end)

    test("complete caption and description measurements grow beyond clipped single-line TextBounds", function()
        local world, hub = fixture()
        local longCaption = "Caption now wraps across several complete lines"
        local longDescription = "Description also needs more lines than its current label can render"
        world.measureText = function(request)
            local height = request.Text == longCaption and 112 or request.Text == longDescription and 84 or request.Size
            return { Bounds = Mock.Vector2.new(math.min(request.Width, 80), height) }
        end
        local tab = hub:CreateTab("Text measurements")
        local first = tab:AddToggle("Caption", false, nil, "first", { Description = "Description" })
        local second = tab:AddToggle("Following row", false, nil, "second")
        world:setTextBounds(first.Caption, 60, 13)
        world:setTextBounds(first.Description, 60, 11.5)
        world:advance(0)
        local original = first.Frame.Size.Y.Offset
        first.Caption.Text = longCaption
        first.Description.Text = longDescription
        world:advance(0)
        equal(first.Caption.TextBounds.Y, 13, "the caption's visible bounds remain clipped")
        equal(first.Description.TextBounds.Y, 11.5, "the description's visible bounds remain clipped")
        assert(first.Caption.Size.Y.Offset >= 112 and first.Description.Size.Y.Offset >= 84, "labels must use complete service measurements")
        assert(first.Frame.Size.Y.Offset >= 112 + 84, "both complete text blocks must fit in the row")
        equal(latestMeasurement(world, longCaption).Font, first.Caption.FontFace)
        equal(latestMeasurement(world, longDescription).Font, first.Description.FontFace)
        equal(second.Frame.Position.Y.Offset, first.Frame.Position.Y.Offset + first.Frame.Size.Y.Offset, "following row placement")
        local expanded = first.Frame.Size.Y.Offset
        first.Caption.Text, first.Description.Text = "Caption", "Description"
        world:advance(0)
        assert(first.Frame.Size.Y.Offset < expanded and first.Frame.Size.Y.Offset <= original, "short text must invalidate and shrink cached measurements")
    end)

    test("text measurement cache invalidates width, actual font and font size", function()
        local world, hub = fixture({ Width = 1400, Height = 900 })
        local text = "Width-sensitive measured caption"
        world.measureText = function(request)
            local lines = request.Width < 300 and 5 or 2
            local factor = request.Font.Family == "fixture://wide-font" and 2 or 1
            return { Bounds = Mock.Vector2.new(math.min(80, request.Width), request.Size * lines * factor) }
        end
        local control = hub:CreateTab("Measured cache"):AddToggle(text, false)
        world:setTextBounds(control.Caption, 60, 13)
        world:advance(0)
        local wide = latestMeasurement(world, text)
        local count = #measurements(world, text)
        for _ = 1, 15 do hub:_layout() end
        world:advance(0)
        equal(#measurements(world, text), count, "stable layout must reuse a complete measurement")
        world:resize(390, 844)
        local narrow = latestMeasurement(world, text)
        assert(narrow.Width < wide.Width, "viewport narrowing must request the new content width")
        assert(control.Caption.Size.Y.Offset >= narrow.Bounds.Y and narrow.Bounds.Y > wide.Bounds.Y)
        local alternate = world.env.Font.new("fixture://wide-font", world.Enum.FontWeight.Bold)
        control.Caption.FontFace = alternate
        world:advance(0)
        local fontChanged = latestMeasurement(world, text)
        equal(fontChanged.Font, alternate)
        assert(fontChanged.Bounds.Y > narrow.Bounds.Y and control.Caption.Size.Y.Offset >= fontChanged.Bounds.Y)
        control.Caption.TextSize = 24
        world:advance(0)
        local sizeChanged = latestMeasurement(world, text)
        equal(sizeChanged.Size, 24, "measurement must use the object's current TextSize")
        assert(control.Caption.Size.Y.Offset >= sizeChanged.Bounds.Y and sizeChanged.Bounds.Y > fontChanged.Bounds.Y)
        equal(control.Caption.TextBounds.Y, 13, "clipped bounds must not control cache invalidation")
        assert(wide.Params._destroyed and narrow.Params._destroyed and fontChanged.Params._destroyed, "invalidating any cache key must release previous parameters")
    end)

    test("stale asynchronous measurements cannot replace a newer text result", function()
        local world, hub = fixture()
        local slow, current = "Slow old caption", "Current caption"
        world.measureText = function(request)
            if request.Text == slow then return { Delay = 1, Bounds = Mock.Vector2.new(70, 240) } end
            if request.Text == current then return { Delay = 0.1, Bounds = Mock.Vector2.new(70, 72) } end
            return { Bounds = Mock.Vector2.new(70, request.Size) }
        end
        local caption = hub:CreateTab("Stale results"):AddLabel("Initial")
        world:setTextBounds(caption, 60, 13)
        world:advance(0)
        caption.Text = slow
        world:advance(0)
        local pending = latestMeasurement(world, slow)
        equal(pending.Completed, false)
        equal(hub._Tasks[pending.Thread], true, "a yielding measurement must remain owned by the hub")
        local originalCancel = world.task.cancel
        world.task.cancel = function(thread)
            if thread == pending.Thread then error("fixture keeps the old request running to exercise the stale-result guard") end
            originalCancel(thread)
        end
        caption.Text = current
        world:advance(0.11)
        assert(pending.Params._destroyed, "text invalidation must destroy the old parameter object")
        local latest = latestMeasurement(world, current)
        equal(latest.Completed, true)
        assert(caption.Size.Y.Offset >= 72 and caption.Size.Y.Offset < 240)
        local height = caption.Parent.Size.Y.Offset
        world:advance(1)
        equal(pending.Completed, true, "the old request must actually return for this regression")
        equal(caption.Text, current)
        equal(caption.Parent.Size.Y.Offset, height, "a stale result must not overwrite current layout")
        equal(hub._Tasks[pending.Thread], nil, "completion must release the old task")
        world.task.cancel = originalCancel
    end)

    test("unload cancels yielding text measurement tasks and destroys their parameters", function()
        local world, hub = fixture()
        world.measureText = function() return { Delay = 5, Bounds = Mock.Vector2.new(70, 160) } end
        hub:CreateTab("Pending text cleanup"):AddLabel("Pending caption")
        world:advance(0)
        local pending = latestMeasurement(world, "Pending caption")
        equal(pending.Completed, false)
        equal(hub._Tasks[pending.Thread], true, "task ownership must survive TextService yielding")
        assert(not pending.Params._destroyed)
        hub:Unload()
        equal(world.cancelled[pending.Thread], true, "unload must cancel the measuring thread")
        assertMeasurementParamsDestroyed(world)
        equal(next(hub._Tasks), nil)
        equal(next(world.tasks), nil)
        world:advance(6)
        equal(pending.Completed, false, "cancelled measurement must never resume")
        equal(#world:liveScreens(), 0)
        equal(world:serviceConnectionCount(), 0)
    end)

    test("disposing a row releases a pending measurement and ignores its late result", function()
        local world, hub = fixture()
        world.measureText = function() return { Delay = 1, Bounds = Mock.Vector2.new(70, 160) } end
        local tab = hub:CreateTab("Disposed text")
        local caption = tab:AddLabel("Disposed caption")
        world:advance(0)
        local pending = latestMeasurement(world, "Disposed caption")
        equal(pending.Completed, false)
        table.remove(tab.Sections[1].Rows, 1)
        local frame = caption.Parent
        hub:_dispose(frame)
        assert(frame._destroyed and caption._destroyed)
        assert(pending.Params._destroyed, "disposal must destroy measuring parameters independently of the ScreenGui")
        world:advance(2)
        equal(hub._Tasks[pending.Thread], nil)
        assert(hub.ScreenGui and not hub.ScreenGui._destroyed, "disposing a row must leave the hub usable")
    end)

    test("measurement API failures keep fallback layout usable and allow later text to recover", function()
        local world, hub = fixture()
        local failing = true
        world.measureText = function()
            if failing then return { Delay = 0.1, Error = "fixture text measurement failure" } end
            return { Bounds = Mock.Vector2.new(70, 96) }
        end
        world.services.TextService.GetTextSize = function() return Mock.Vector2.new(70, 42) end
        local caption = hub:CreateTab("Measurement fallback"):AddLabel("Fallback caption")
        world:setTextBounds(caption, 60, 13)
        world:advance(0)
        local request = latestMeasurement(world, "Fallback caption")
        assert(caption.Parent.Size.Y.Offset >= 42, "pending measurements need a complete fallback height")
        world:advance(0.11)
        equal(request.Completed, true)
        assert(request.Error)
        assert(caption.Parent.Size.Y.Offset >= 42, "API failure must retain a usable fallback")
        equal(hub._Tasks[request.Thread], nil)
        failing = false
        caption.Text = "Recovered caption"
        world:advance(0)
        equal(latestMeasurement(world, "Recovered caption").Completed, true)
        assert(caption.Size.Y.Offset >= 96, "new text must recover actual-font measurement")
        hub:Unload()
        assertMeasurementParamsDestroyed(world)
    end)

    test("local asset roots create font descriptor directories and relayout measured font heights", function()
        local world, hub = fixture({ CustomAssets = true, StrictFolders = true })
        local root, destination = "fixture-assets", "potassium_hub/assets/reference-v1"
        world.shared.PotassiumAssetRoot = root
        world.folders[root] = true
        for _, name in ipairs({ "inter-regular.ttf", "inter-medium.ttf", "inter-semibold.ttf", "lucide.ttf", "marble.png", "marble-loop.png" }) do
            world.files[root .. "/" .. name] = string.rep("local asset transport ", 2)
        end
        local caption = hub:CreateTab("Loaded fonts"):AddLabel("Measured font height")
        local original = caption.Parent.Size.Y.Offset
        world:setTextBounds(caption, 60, 13)
        world.measureText = function(request)
            if request.Text == caption.Text and request.Font.Family:find(".ttf.json", 1, true) then
                return { Bounds = Mock.Vector2.new(80, 96) }
            end
            return {}
        end
        equal(world.folders[destination], nil, "the default descriptor directory starts absent")
        world:advance(0)
        equal(world.folders[destination], true)
        for _, name in ipairs({ "inter-regular.ttf", "inter-medium.ttf", "inter-semibold.ttf", "lucide.ttf" }) do
            local descriptor = world.services.HttpService:JSONDecode(assert(world.files[destination .. "/" .. name .. ".json"], "missing font descriptor " .. name))
            equal(descriptor.faces[1].assetId, "rbxasset://offline/" .. root .. "/" .. name)
        end
        assert(caption.FontFace.Family:find(destination, 1, true), "the custom font must reach the text instance")
        assert(caption.Parent.Size.Y.Offset > original and caption.Parent.Size.Y.Offset >= 110, "font application must relayout actual measured heights")
        equal(latestMeasurement(world, caption.Text).Font, caption.FontFace)
        equal(caption.TextBounds.Y, 13, "actual font measurement must not depend on visible bounds")
        equal(#world.requests, 0)
    end)

    test("marble animation reads all padded atlas cells and wraps without sampling gutters", function()
        local world, hub = fixture({ CustomAssets = true }, { Animations = true })
        world.shared.PotassiumAssets = {}
        for _, name in ipairs({ "inter-regular.ttf", "inter-medium.ttf", "inter-semibold.ttf", "lucide.ttf", "marble.png", "marble-loop.png" }) do
            world.shared.PotassiumAssets[name] = string.rep("offline asset transport fixture ", 2)
        end
        equal(hub.Marble.Image, "", "assets must load after construction")
        world:advance(0)
        assert(hub.Marble.Image:find("marble-loop.png", 1, true), "the atlas must reach the rendered ImageLabel")
        equal(hub.Marble.ImageRectSize, Mock.Vector2.new(558, 50))
        for frame = 0, 63 do
            local offset = hub.Marble.ImageRectOffset
            equal(offset.X, 1 + (frame % 4) * 560, "frame " .. frame .. " x")
            equal(offset.Y, 1 + math.floor(frame / 4) * 52, "frame " .. frame .. " y")
            assert(offset.X + hub.Marble.ImageRectSize.X < 2240 and offset.Y + hub.Marble.ImageRectSize.Y < 832, "frame sampling must stay inside the atlas padding")
            world:advance(0.125)
        end
        equal(hub.Marble.ImageRectOffset, Mock.Vector2.new(1, 1), "eight second loop wrap")
        world:advance(0.125)
        hub.Animations = false
        world:advance(0)
        equal(hub.Marble.ImageRectOffset, Mock.Vector2.new(1, 1), "disabled animation must use the first cell")
        equal(#world.requests, 0, "supplied asset bytes must avoid HTTP")
        equal(next(hub._Tasks), nil, "completed asset loading must release its handle")
    end)

    test("completed delayed tasks release handles and unload cancels pending handles", function()
        local world, hub = fixture()
        equal(countEntries(hub._Tasks), 1, "deferred asset task")
        world:advance(0)
        equal(next(hub._Tasks), nil)
        for index = 1, 25 do
            hub:Notify("Notification " .. index, "Tracked lifetime", 0.25)
            equal(countEntries(hub._Tasks), 1)
            world:advance(0.25)
            equal(next(hub._Tasks), nil, "expired notification must release its task handle")
            equal(#hub.ToastLayer:GetChildren(), 0)
        end
        for index = 1, 3 do hub:Notify("Pending " .. index, "Cancel during unload", 20) end
        equal(countEntries(hub._Tasks), 3)
        hub:Unload()
        equal(next(hub._Tasks), nil)
        equal(next(world.tasks), nil, "cancel must reach every pending task")
        world:advance(21)
        equal(#world:liveScreens(), 0)
        equal(next(world.tasks), nil)
    end)

    test("all controls register flags and avoid callbacks during construction", function()
        local world, hub = fixture()
        local tab, calls = hub:CreateTab("Controls"), 0
        local function callback() calls += 1 end
        tab:AddSection("First card")
        local text = tab:AddLabel("A visible label")
        local paragraph = tab:AddParagraph("Paragraph", "A paragraph with wrapped text.")
        local action = tab:AddButton("Action", callback)
        local controls = {
            tab:AddToggle("Enabled", false, callback, "enabled", { Description = "Description", Favorite = true }),
            tab:AddSlider("Amount", 0, 10, 2.5, callback, "amount", { Step = 0.25, Suffix = " px", Description = "Precise amount" }),
            tab:AddDropdown("Mode", { "Alpha", "Beta" }, "Alpha", callback, "mode"),
            tab:AddInput("Name", "initial", callback, "name"),
            tab:AddKeybind("Binding", world.Enum.KeyCode.K, callback, "binding"),
            tab:AddColorPicker("Tint", Mock.Color3.fromRGB(12, 34, 56), callback, "tint"),
        }
        equal(text.ClassName, "TextLabel")
        equal(paragraph.ClassName, "TextLabel")
        equal(action.ClassName, "TextButton")
        for index, flag in ipairs({ "enabled", "amount", "mode", "name", "binding", "tint" }) do
            local control = controls[index]
            assert(type(control.Set) == "function" and type(control.Get) == "function")
            assert(control.Frame:IsA("GuiObject"))
            equal(control.Frame.Parent, text.Parent.Parent, "rows share the active section card")
            equal(hub.Flags[flag], control, "flag registry")
        end
        tab:AddSection("Second card")
        local other = tab:AddToggle("Separate", true, callback, "other")
        assert(other.Frame.Parent ~= controls[1].Frame.Parent, "AddSection must start a new card")
        world:advance(0)
        equal(calls, 0, "construction callback count")
    end)

    test("Set updates every control and invokes each callback exactly once", function()
        local world, hub = fixture()
        local tab, counts, values = hub:CreateTab("Controls"), {}, {}
        local function callback(flag)
            return function(value) counts[flag] = (counts[flag] or 0) + 1 values[flag] = value end
        end
        local toggle = tab:AddToggle("Enabled", false, callback("toggle"), "toggle")
        local slider = tab:AddSlider("Level", 0, 10, 2, callback("slider"), "slider", { Step = 0.25 })
        local dropdown = tab:AddDropdown("Mode", { "A", "B" }, "A", callback("dropdown"), "dropdown")
        local input = tab:AddInput("Text", "old", callback("input"), "input")
        local key = tab:AddKeybind("Key", world.Enum.KeyCode.K, callback("key"), "key")
        local color = tab:AddColorPicker("Color", Mock.Color3.new(), callback("color"), "color")
        toggle.Set(true)
        slider.Set(2.88)
        dropdown.Set("B")
        input.Set("new text")
        key.Set("Enum.KeyCode.J")
        color.Set(Mock.Color3.fromRGB(25, 50, 75))
        for _, flag in ipairs({ "toggle", "slider", "dropdown", "input", "key", "color" }) do equal(counts[flag], 1, flag .. " callback count") end
        equal(toggle.Get(), true)
        equal(slider.Get(), 3)
        equal(dropdown.Get(), "B")
        equal(input.Get(), "new text")
        equal(key.Get(), world.Enum.KeyCode.J)
        colorEqual(color.Get(), Mock.Color3.fromRGB(25, 50, 75))
        equal(values.toggle, toggle.Get())
        equal(values.key, key.Get())
    end)

    test("invalid setters preserve state and slider bounds remain usable", function()
        local world, hub = fixture()
        local tab, calls = hub:CreateTab("Validation"), 0
        local function callback() calls += 1 end
        local toggle = tab:AddToggle("Toggle", true, callback)
        local slider = tab:AddSlider("Slider", -5, 5, 0, callback, nil, { Step = 0.5 })
        local dropdown = tab:AddDropdown("Choice", { "A", "B" }, "A", callback)
        local input = tab:AddInput("Text", "good", callback)
        local key = tab:AddKeybind("Key", world.Enum.KeyCode.K, callback)
        local color = tab:AddColorPicker("Color", Mock.Color3.new(1, 0, 0), callback)
        toggle.Set("false")
        slider.Set(0 / 0)
        slider.Set(math.huge)
        slider.Set("3")
        dropdown.Set("missing")
        input.Set({})
        key.Set("NoSuchKey")
        key.Set(world.Enum.KeyCode.End)
        key.Set(world.Enum.KeyCode.RightControl)
        color.Set("#FFFFFF")
        equal(calls, 0)
        equal(toggle.Get(), true)
        equal(slider.Get(), 0)
        equal(dropdown.Get(), "A")
        equal(input.Get(), "good")
        equal(key.Get(), world.Enum.KeyCode.K)
        colorEqual(color.Get(), Mock.Color3.new(1, 0, 0))
        slider.Set(-100)
        equal(slider.Get(), -5)
        slider.Set(100)
        equal(slider.Get(), 5)
        equal(calls, 2)
        equal(pcall(function() tab:AddSlider("Bad range", 2, 2, 2) end), false)
        equal(pcall(function() tab:AddSlider("NaN range", 0, 0 / 0, 0) end), false)
    end)

    test("SetExact preserves between-step values, clamps bounds and rejects invalid values", function()
        local _, hub = fixture()
        local tab, retired = hub:CreateTab("Exact slider setters"), {}
        for _, preset in ipairs(offStepPresets) do
            local calls, received = 0, nil
            local control = tab:AddSlider(preset.Label, preset.Minimum, preset.Maximum, preset.Default, function(value)
                calls += 1
                received = value
            end, preset.Flag, { Step = preset.Step })
            assert(type(control.SetExact) == "function", "slider must expose SetExact")
            equal(calls, 0, "construction callbacks")
            control.Set(preset.Maximum)
            calls = 0
            control.SetExact(preset.Default)
            equal(control.Get(), preset.Default, preset.Flag .. " exact value")
            equal(received, preset.Default, preset.Flag .. " exact callback value")
            equal(calls, 1, preset.Flag .. " exact callback count")
            local percent = (preset.Default - preset.Minimum) / (preset.Maximum - preset.Minimum)
            near(find(control.Frame, "Fill").Size.X.Scale, percent, "exact slider fill")
            near(find(control.Frame, "Thumb").Position.X.Scale, percent, "exact slider thumb")
            control.SetExact(preset.Minimum - preset.Step)
            equal(control.Get(), preset.Minimum, "lower clamp")
            equal(received, preset.Minimum)
            equal(calls, 2)
            control.SetExact(preset.Maximum + preset.Step)
            equal(control.Get(), preset.Maximum, "upper clamp")
            equal(received, preset.Maximum)
            equal(calls, 3)
            control.SetExact(preset.Default)
            equal(calls, 4)
            local invalid = table.pack(nil, false, "0.28", {}, 0 / 0, math.huge, -math.huge)
            for index = 1, invalid.n do control.SetExact(invalid[index]) end
            equal(control.Get(), preset.Default, "invalid exact setters must preserve state")
            equal(calls, 4, "invalid exact setters must not invoke callbacks")
            table.insert(retired, { Control = control, Preset = preset, Calls = function() return calls end })
        end
        hub:Unload()
        for _, record in ipairs(retired) do
            record.Control.SetExact(record.Preset.Maximum)
            equal(record.Control.Get(), record.Preset.Default, "exact setter after unload")
            equal(record.Calls(), 4, "no callback after unload")
        end
    end)

    test("ordinary Set and pointer input still snap after exact slider restoration", function()
        local world, hub = fixture()
        local tab = hub:CreateTab("Exact and stepped input")
        for _, preset in ipairs(offStepPresets) do
            local calls, received = 0, nil
            local control = tab:AddSlider(preset.Label, preset.Minimum, preset.Maximum, preset.Default, function(value)
                calls += 1
                received = value
            end, preset.Flag, { Step = preset.Step })
            assert(type(control.SetExact) == "function", "slider must expose SetExact")
            control.SetExact(preset.Default)
            equal(control.Get(), preset.Default)
            equal(calls, 1)
            control.Set(preset.Default)
            near(control.Get(), preset.Snapped, preset.Flag .. " ordinary setter snapping")
            near(received, preset.Snapped)
            equal(calls, 2)
            control.SetExact(preset.Default)
            equal(calls, 3)
            local track, hit = find(control.Frame, "Track"), find(control.Frame, "SliderHit")
            local percent = (preset.Default - preset.Minimum) / (preset.Maximum - preset.Minimum)
            local held = world:input("MouseButton1", nil, track.AbsolutePosition.X + track.AbsoluteSize.X * percent, 0)
            hit.InputBegan:Fire(held)
            near(control.Get(), preset.Snapped, preset.Flag .. " pointer snapping")
            near(received, preset.Snapped)
            equal(calls, 4, "one callback per pointer update")
            world.services.UserInputService.InputEnded:Fire(held)
            equal(calls, 4, "release callback count")
        end
    end)

    test("real button and toggle events change state with one callback per action", function()
        local world, hub = fixture()
        local tab, toggleCalls, buttonCalls = hub:CreateTab("Events"), 0, 0
        local toggle = tab:AddToggle("Toggle", false, function() toggleCalls += 1 end, "toggle")
        local action = tab:AddButton("Action", function() buttonCalls += 1 end)
        world:click(find(toggle.Frame, "Toggle"))
        equal(toggle.Get(), true)
        equal(toggleCalls, 1)
        world:click(find(toggle.Frame, "LabelHit"))
        equal(toggle.Get(), false)
        equal(toggleCalls, 2)
        world:click(action)
        equal(buttonCalls, 1)
    end)

    test("hover exit preserves current toggle and swatch colors without callbacks", function()
        local world, hub = fixture(nil, { Animations = true })
        local tab, calls = hub:CreateTab("Hover"), 0
        local toggle = tab:AddToggle("Enabled", true, function() calls += 1 end)
        local color = tab:AddColorPicker("Tint", Mock.Color3.fromRGB(20, 80, 140), function() calls += 1 end)
        local track, swatch = find(toggle.Frame, "Toggle"), find(color.Frame, "Color")
        local enabledColor = track.BackgroundColor3
        for _, field in ipairs({ track, swatch }) do
            field.MouseEnter:Fire()
            field.MouseLeave:Fire()
        end
        colorEqual(track.BackgroundColor3, enabledColor)
        colorEqual(swatch.BackgroundColor3, color.Get())
        equal(calls, 0, "hover is a presentation event")
        track.MouseEnter:Fire()
        toggle.Set(false)
        local disabledColor = track.BackgroundColor3
        track.MouseLeave:Fire()
        colorEqual(track.BackgroundColor3, disabledColor)
        assert(track.BackgroundColor3 ~= enabledColor)
        swatch.MouseEnter:Fire()
        color.Set(Mock.Color3.fromRGB(180, 60, 40))
        swatch.MouseLeave:Fire()
        colorEqual(swatch.BackgroundColor3, color.Get())
        world:advance(0.25)
        colorEqual(swatch.BackgroundColor3, color.Get())
        equal(calls, 2, "only Set calls invoke callbacks")
    end)

    test("slider mouse drag, release and keyboard events use the stepped value", function()
        local world, hub = fixture()
        local calls = 0
        local control = hub:CreateTab("Slider"):AddSlider("Amount", 0, 10, 0, function() calls += 1 end, "amount", { Step = 0.5 })
        local track, hit = find(control.Frame, "Track"), find(control.Frame, "SliderHit")
        local x, width = track.AbsolutePosition.X, track.AbsoluteSize.X
        local held = world:input("MouseButton1", nil, x + width * 0.25, 0)
        hit.InputBegan:Fire(held)
        equal(control.Get(), 2.5)
        world.services.UserInputService.InputChanged:Fire(world:input("MouseMovement", nil, x + width * 0.75, 0))
        equal(control.Get(), 7.5)
        world.services.UserInputService.InputEnded:Fire(held)
        world.services.UserInputService.InputChanged:Fire(world:input("MouseMovement", nil, x, 0))
        equal(control.Get(), 7.5, "released mouse must stop dragging")
        hit.InputBegan:Fire(world:input("Keyboard", "Left"))
        equal(control.Get(), 7)
        hit.InputBegan:Fire(world:input("Keyboard", "Right"))
        equal(control.Get(), 7.5)
        equal(calls, 4)
    end)

    test("slider touch drag ignores a second pointer and stops on release", function()
        local world, hub = fixture({ TouchEnabled = true })
        local calls = 0
        local control = hub:CreateTab("Touch"):AddSlider("Amount", 0, 10, 0, function() calls += 1 end, "touch")
        local track, hit = find(control.Frame, "Track"), find(control.Frame, "SliderHit")
        local x, width = track.AbsolutePosition.X, track.AbsoluteSize.X
        local held = world:input("Touch", nil, x + width * 0.2, 0)
        hit.InputBegan:Fire(held)
        local other = world:input("Touch", nil, x + width, 0)
        world.services.UserInputService.InputChanged:Fire(other)
        equal(control.Get(), 2)
        world.services.UserInputService.InputEnded:Fire(other)
        held.Position = Mock.Vector3.new(x + width * 0.8, 0, 0)
        world.services.UserInputService.InputChanged:Fire(held)
        equal(control.Get(), 8)
        world.services.UserInputService.InputEnded:Fire(held)
        held.Position = Mock.Vector3.new(x, 0, 0)
        world.services.UserInputService.InputChanged:Fire(held)
        equal(control.Get(), 8)
        equal(calls, 2)
    end)

    test("dropdown popup selects once and dismisses through page, key and overlay events", function()
        local world, hub = fixture()
        local tab, calls = hub:CreateTab("Options"), 0
        local control = tab:AddDropdown("Mode", { "A", "B", "C" }, "A", function() calls += 1 end, "mode")
        local field = find(control.Frame, "Dropdown")
        world:click(field)
        equal(hub.PopupLayer.Visible, true)
        equal(calls, 0)
        world:click(find(hub.PopupLayer, "Option_2"))
        equal(control.Get(), "B")
        equal(calls, 1)
        equal(hub.PopupLayer.Visible, false)
        world:click(field)
        tab.Page.CanvasPosition = Mock.Vector2.new(0, 10)
        equal(hub.PopupLayer.Visible, false)
        world:click(field)
        world:press("Escape")
        equal(hub.PopupLayer.Visible, false)
        world:click(field)
        world:click(find(hub.PopupLayer, "Dismiss"))
        equal(hub.PopupLayer.Visible, false)
        equal(calls, 1)
    end)

    test("dropdown owns option copies and SetOptions calls back only when the selection changes", function()
        local world, hub = fixture()
        local values, calls, received = { "A", "B" }, 0, nil
        local control = hub:CreateTab("Dropdown options"):AddDropdown("Choice", values, "B", function(value)
            calls += 1
            received = value
        end, "choice")
        local field = find(control.Frame, "Dropdown")
        values[2] = "Injected"
        world:click(field)
        equal(find(find(hub.PopupLayer, "Option_2"), "Caption").Text, "B", "construction must copy the choices")
        control.SetOptions({ "B", "C" })
        equal(hub.PopupLayer.Visible, false, "replacing options closes the existing popup")
        equal(control.Get(), "B")
        equal(calls, 0, "an unchanged selection must not call back")
        local replacements = { "C", "D" }
        control.SetOptions(replacements)
        equal(control.Get(), "C")
        equal(received, "C")
        equal(calls, 1)
        replacements[1] = "Injected"
        world:click(field)
        equal(find(find(hub.PopupLayer, "Option_1"), "Caption").Text, "C", "SetOptions must copy its argument")
        world:click(find(hub.PopupLayer, "Option_2"))
        equal(control.Get(), "D")
        equal(calls, 2)
        control.SetOptions({ "D", "C" })
        equal(calls, 2)
        control.SetOptions({})
        equal(control.Get(), nil)
        equal(received, nil)
        equal(calls, 3, "clearing a selection calls back once")
        control.SetOptions({})
        equal(calls, 3, "an already empty selection does not call back")
        world:click(field)
        equal(hub.PopupLayer.Visible, false, "empty options must not open a popup")
    end)

    test("popup replacement and tab selection dispose old popup instances", function()
        local world, hub = fixture()
        local first, second = hub:CreateTab("First"), hub:CreateTab("Second")
        local one = first:AddDropdown("One", { "A", "B" }, "A")
        local two = first:AddDropdown("Two", { "C", "D" }, "C")
        world:click(find(one.Frame, "Dropdown"))
        local old = find(hub.PopupLayer, "Popup")
        world:click(find(two.Frame, "Dropdown"))
        assert(old._destroyed)
        equal(#hub.PopupLayer:GetChildren(), 2, "one dismiss overlay and one popup")
        second:Select()
        equal(hub.PopupLayer.Visible, false)
        equal(second.Page.Visible, true)
        equal(first.Page.Visible, false)
    end)

    test("popup disposal cancels descendant tweens and releases tracked connections", function()
        local world, hub = fixture(nil, { Animations = true })
        local control = hub:CreateTab("Popup animations"):AddDropdown("Choice", { "A", "B" }, "A")
        world:advance(0.25)
        world:click(find(control.Frame, "Dropdown"))
        local popup = find(hub.PopupLayer, "Popup")
        local option = find(popup, "Option_1")
        option.MouseEnter:Fire()
        local tween = assert(hub._Tweens[option], "hover must create a tracked tween")
        equal(tween.PlaybackState, world.Enum.PlaybackState.Playing)
        local connections = table.clone(hub._Scoped[option])
        local descendants = popup:GetDescendants()
        table.insert(descendants, popup)
        world:press("Escape")
        equal(tween.PlaybackState, world.Enum.PlaybackState.Cancelled)
        for _, instance in ipairs(descendants) do
            assert(instance._destroyed)
            equal(hub._Scoped[instance], nil, "disposed connection owner")
            equal(hub._Tweens[instance], nil, "disposed tween target")
            equal(hub._Text[instance], nil, "disposed text target")
            equal(hub._Icons[instance], nil, "disposed icon target")
        end
        for _, connection in ipairs(connections) do equal(connection.Connected, false) end
        world:advance(1)
        equal(hub.PopupLayer.Visible, false)
    end)

    test("input commits on focus loss and focused or processed hotkeys are ignored", function()
        local world, hub = fixture()
        local calls = 0
        local control = hub:CreateTab("Input"):AddInput("Text", "initial", function() calls += 1 end, "text")
        local field = find(control.Frame, "Input")
        field:CaptureFocus()
        field.Text = "edited\nwith a quote \""
        world:press("RightControl")
        world:press("End")
        equal(hub.Visible, true)
        assert(hub.ScreenGui)
        equal(calls, 0)
        field:ReleaseFocus(true)
        equal(control.Get(), "edited\nwith a quote \"")
        equal(calls, 1)
        world:press("RightControl", true)
        equal(hub.Visible, true)
        world:press("RightControl")
        equal(hub.Visible, false)
        equal(hub.Main.Visible, false)
        equal(hub.MiniPill.Visible, true)
        world:press("RightControl")
        equal(hub.Visible, true)
    end)

    test("keybind capture supports cancellation, reserved keys and string setters", function()
        local world, hub = fixture()
        local calls, received = 0, nil
        local control = hub:CreateTab("Keys"):AddKeybind("Binding", world.Enum.KeyCode.K, function(key) calls += 1 received = key end, "binding")
        local field = find(control.Frame, "Keybind")
        world:click(field)
        world:press("J")
        equal(control.Get(), world.Enum.KeyCode.J)
        equal(received, world.Enum.KeyCode.J)
        equal(calls, 1)
        world:press("J")
        equal(calls, 1, "the callback updates the binding rather than executing a game action")
        world:click(field)
        world:press("Escape")
        equal(control.Get(), world.Enum.KeyCode.J)
        equal(calls, 1)
        world:click(field)
        world:press("RightControl")
        equal(hub.Visible, true)
        equal(control.Get(), world.Enum.KeyCode.J)
        control.Set("L")
        equal(control.Get(), world.Enum.KeyCode.L)
        equal(calls, 2)
    end)

    test("legacy None keybinds normalize to Unknown on construction, Set and config load", function()
        local world, hub = fixture()
        local tab, calls, received = hub:CreateTab("Legacy keybinds"), 0, nil
        local control = tab:AddKeybind("Legacy binding", "None", function(key)
            calls += 1
            received = key
        end, "legacyBinding")
        local caption = find(find(control.Frame, "Keybind"), "Caption")
        equal(control.Get(), world.Enum.KeyCode.Unknown)
        equal(caption.Text, "Unknown")
        equal(calls, 0, "legacy constructor callbacks")
        control.Set("J")
        equal(control.Get(), world.Enum.KeyCode.J)
        equal(calls, 1)
        control.Set("None")
        equal(control.Get(), world.Enum.KeyCode.Unknown, "None setter must clear the previous binding")
        equal(received, world.Enum.KeyCode.Unknown)
        equal(caption.Text, "Unknown")
        equal(calls, 2, "None setter callback count")
        control.Set("K")
        equal(calls, 3)
        world.files["potassium_hub/configs/UiTests/legacy_binding.json"] = '{"legacyBinding":"None"}'
        equal(hub:LoadConfig("legacy_binding"), true)
        equal(control.Get(), world.Enum.KeyCode.Unknown, "legacy config must clear the previous binding")
        equal(received, world.Enum.KeyCode.Unknown)
        equal(calls, 4, "legacy config callback count")
        equal(hub:SaveConfig("normalized_binding"), true)
        local normalized = world.services.HttpService:JSONDecode(world.files["potassium_hub/configs/UiTests/normalized_binding.json"])
        equal(normalized.legacyBinding, "Unknown")
        equal(calls, 4, "saving must not invoke callbacks")
        world:press("Unknown")
        equal(calls, 4)
        equal(hub.Visible, true)
    end)

    test("color picker hex and channel input produce Color3 callbacks", function()
        local world, hub = fixture()
        local calls = 0
        local control = hub:CreateTab("Color"):AddColorPicker("Tint", Mock.Color3.new(0, 0, 0), function() calls += 1 end, "tint")
        world:click(find(control.Frame, "Color"))
        local hex = find(hub.PopupLayer, "Hex")
        hex:CaptureFocus()
        hex.Text = "#336699"
        hex:ReleaseFocus(true)
        colorEqual(control.Get(), Mock.Color3.fromRGB(51, 102, 153))
        equal(calls, 1)
        hex.Text = "invalid"
        hex:ReleaseFocus(true)
        equal(calls, 1)
        equal(hex.Text, "#336699")
        local red = find(hub.PopupLayer, "Channel_1")
        local held = world:input("MouseButton1", nil, red.AbsolutePosition.X, 0)
        red.InputBegan:Fire(held)
        near(control.Get().R, 0)
        world.services.UserInputService.InputChanged:Fire(world:input("MouseMovement", nil, red.AbsolutePosition.X + red.AbsoluteSize.X * 0.75, 0))
        near(control.Get().R, 0.75)
        near(control.Get().G, 102 / 255)
        near(control.Get().B, 153 / 255)
        world.services.UserInputService.InputEnded:Fire(held)
        equal(calls, 3)
    end)

    test("tiny viewport color picker scrolls all channels and hex input into view", function()
        local world, hub = fixture({ Width = 220, Height = 120 })
        local calls = 0
        local control = hub:CreateTab("Tiny color picker"):AddColorPicker("Tint", Mock.Color3.new(), function() calls += 1 end)
        world:click(find(control.Frame, "Color"))
        local popup, content = find(hub.PopupLayer, "Popup"), find(hub.PopupLayer, "PickerContent")
        equal(content.ClassName, "ScrollingFrame")
        equal(content.CanvasSize.Y.Offset, 216)
        equal(content.ScrollingDirection, world.Enum.ScrollingDirection.Y)
        assert(content.AbsoluteSize.Y < content.CanvasSize.Y.Offset, "the tiny picker must provide scrollable overflow")
        local hex = find(content, "Hex")
        local before = hex.AbsolutePosition.Y
        local scroll = content.CanvasSize.Y.Offset - content.AbsoluteSize.Y
        content.CanvasPosition = Mock.Vector2.new(0, scroll)
        near(hex.AbsolutePosition.Y, before - scroll, "scroll must move the input through the popup")
        assert(hex.AbsolutePosition.Y >= popup.AbsolutePosition.Y and hex.AbsolutePosition.Y + hex.AbsoluteSize.Y <= popup.AbsolutePosition.Y + popup.AbsoluteSize.Y, "hex input must fit in the scrolled viewport")
        hex:CaptureFocus()
        hex.Text = "#102030"
        hex:ReleaseFocus(true)
        colorEqual(control.Get(), Mock.Color3.fromRGB(16, 32, 48))
        local blue = find(content, "Channel_3")
        local held = world:input("Touch", nil, blue.AbsolutePosition.X + blue.AbsoluteSize.X * 0.5, blue.AbsolutePosition.Y)
        blue.InputBegan:Fire(held)
        near(control.Get().B, 0.5)
        world.services.UserInputService.InputEnded:Fire(held)
        equal(calls, 2)
        world:resize(220, 100)
        content.CanvasPosition = Mock.Vector2.new(0, content.CanvasSize.Y.Offset - content.AbsoluteSize.Y)
        assert(hex.AbsolutePosition.Y + hex.AbsoluteSize.Y <= popup.AbsolutePosition.Y + popup.AbsoluteSize.Y, "input remains reachable after resizing")
        world:press("Escape")
        equal(hub.PopupLayer.Visible, false)
        assert(content._destroyed and hex._destroyed)
    end)

    test("color channel touch dragging survives an unrelated finger being released", function()
        local world, hub = fixture({ TouchEnabled = true })
        local calls = 0
        local control = hub:CreateTab("Color touch"):AddColorPicker("Tint", Mock.Color3.new(), function() calls += 1 end)
        world:click(find(control.Frame, "Color"))
        local red = find(hub.PopupLayer, "Channel_1")
        local x, width = red.AbsolutePosition.X, red.AbsoluteSize.X
        local held = world:input("Touch", nil, x + width * 0.25, 0)
        red.InputBegan:Fire(held)
        near(control.Get().R, 0.25)
        local other = world:input("Touch", nil, x + width, 0)
        world.services.UserInputService.InputChanged:Fire(other)
        near(control.Get().R, 0.25, "an unrelated touch must not change the channel")
        world.services.UserInputService.InputEnded:Fire(other)
        held.Position = Mock.Vector3.new(x + width * 0.75, 0, 0)
        world.services.UserInputService.InputChanged:Fire(held)
        near(control.Get().R, 0.75, "releasing an unrelated finger must preserve the active channel drag")
        world.services.UserInputService.InputEnded:Fire(held)
        held.Position = Mock.Vector3.new(x, 0, 0)
        world.services.UserInputService.InputChanged:Fire(held)
        near(control.Get().R, 0.75)
        equal(calls, 2)
    end)

    test("repeated color popups release service and instance event connections", function()
        local world, hub = fixture()
        local control = hub:CreateTab("Leaks"):AddColorPicker("Tint", Mock.Color3.new(0, 0, 0))
        world:advance(0)
        local serviceBaseline, allBaseline = world:serviceConnectionCount(), activeConnections(world)
        for index = 1, 25 do
            world:click(find(control.Frame, "Color"))
            assert(world:serviceConnectionCount() > serviceBaseline)
            if index % 2 == 0 then world:press("Escape") else world:click(find(hub.PopupLayer, "Dismiss")) end
            equal(world:serviceConnectionCount(), serviceBaseline, "popup service connection count")
            equal(activeConnections(world), allBaseline, "popup event connection count")
        end
    end)

    test("favorites declared before controls and SetFavorites keep dock toggles synchronized", function()
        local world, hub = fixture(nil, { Favorites = { "second" } })
        local tab, calls = hub:CreateTab("Favorites"), 0
        tab:AddToggle("First", false, nil, "first", { Favorite = true })
        local second = tab:AddToggle("Second", false, function() calls += 1 end, "second")
        tab:AddSlider("Slider", 0, 10, 1, nil, "slider")
        local chips = favoriteButtons(hub)
        assert(chips.second and not chips.first and not chips.slider)
        local prior = find(chips.second, "State").BackgroundColor3
        world:click(chips.second)
        equal(second.Get(), true)
        equal(calls, 1)
        assert(find(chips.second, "State").BackgroundColor3 ~= prior)
        local baseline = activeConnections(world)
        for _ = 1, 25 do hub:SetFavorites({ "second", "slider", "missing" }) end
        equal(activeConnections(world), baseline, "rebuilding favorites must dispose old chip events")
        chips = favoriteButtons(hub)
        assert(chips.second and not chips.slider and not chips.missing)
        second.Set(false)
        equal(calls, 2)
        equal(find(chips.second, "State").BackgroundColor3, prior)
        hub:SetFavorites({})
        equal(next(favoriteButtons(hub)), nil, "explicitly empty favorites")
    end)

    test("tabs, home, settings, session and visibility controls navigate actual pages", function()
        local world, hub = fixture()
        local first, second, settings = hub:CreateTab("Overview"), hub:CreateTab("Other"), hub:CreateTab("Settings")
        equal(hub.ActiveTab, first)
        world:click(second.RailBtn)
        equal(hub.ActiveTab, second)
        equal(first.Page.Visible, false)
        world:click(hub.HomeButton)
        equal(hub.ActiveTab, first)
        world:click(hub.SettingsButton)
        equal(hub.ActiveTab, settings)
        world:click(hub.SessionButton)
        equal(hub.ActiveTab, settings)
        hub:SetStatus("Ready for review")
        equal(hub.Status.Text, "Ready for review")
        world:click(hub.HideButton)
        equal(hub.Visible, false)
        equal(hub.MiniPill.Visible, true)
        world:click(hub.MiniPill)
        equal(hub.Visible, true)
        equal(hub.MiniPill.Visible, false)
        hub:SetVisible(false)
        equal(hub.Main.Visible, false)
        hub:Toggle()
        equal(hub.Main.Visible, true)
    end)

    test("JSON config round trip restores all six control types once per flag", function()
        local world, hub = fixture()
        local tab, calls = hub:CreateTab("Config"), {}
        local function callback(flag) return function() calls[flag] = (calls[flag] or 0) + 1 end end
        local controls = {
            enabled = tab:AddToggle("Enabled", true, callback("enabled"), "enabled"),
            level = tab:AddSlider("Level", 0, 10, 2.5, callback("level"), "level", { Step = 0.25 }),
            mode = tab:AddDropdown("Mode", { "A", "B" }, "B", callback("mode"), "mode"),
            text = tab:AddInput("Text", "quote \" and newline\n", callback("text"), "text"),
            binding = tab:AddKeybind("Binding", world.Enum.KeyCode.K, callback("binding"), "binding"),
            tint = tab:AddColorPicker("Tint", Mock.Color3.fromRGB(12, 34, 56), callback("tint"), "tint"),
        }
        equal(hub:SaveConfig("roundtrip"), true)
        local path = "potassium_hub/configs/UiTests/roundtrip.json"
        local saved = world.services.HttpService:JSONDecode(assert(world.files[path]))
        equal(saved.enabled, true)
        equal(saved.level, 2.5)
        equal(saved.binding, "K")
        equal(saved.tint.__type, "Color3")
        controls.enabled.Set(false)
        controls.level.Set(9)
        controls.mode.Set("A")
        controls.text.Set("changed")
        controls.binding.Set("J")
        controls.tint.Set(Mock.Color3.new())
        calls = {}
        equal(hub:LoadConfig("roundtrip"), true)
        for flag in pairs(controls) do equal(calls[flag], 1, flag .. " load callback count") end
        equal(controls.enabled.Get(), true)
        equal(controls.level.Get(), 2.5)
        equal(controls.mode.Get(), "B")
        equal(controls.text.Get(), "quote \" and newline\n")
        equal(controls.binding.Get(), world.Enum.KeyCode.K)
        colorEqual(controls.tint.Get(), Mock.Color3.fromRGB(12, 34, 56))
    end)

    test("config round trips restore Voxel slider defaults exactly without step drift", function()
        local world, hub = fixture()
        local tab, controls, calls, received = hub:CreateTab("Exact config sliders"), {}, {}, {}
        for _, preset in ipairs(offStepPresets) do
            local flag = preset.Flag
            controls[flag] = tab:AddSlider(preset.Label, preset.Minimum, preset.Maximum, preset.Default, function(value)
                calls[flag] = (calls[flag] or 0) + 1
                received[flag] = value
            end, flag, { Step = preset.Step })
            equal(controls[flag].Get(), preset.Default, flag .. " unmodified default")
        end
        local toggles = 0
        local enabled = tab:AddToggle("Enabled", false, function() toggles += 1 end, "enabled")
        equal(next(calls), nil, "constructor callback count")
        equal(hub:SaveConfig("between_steps"), true)
        local path = "potassium_hub/configs/UiTests/between_steps.json"
        for cycle = 1, 3 do
            local saved = world.services.HttpService:JSONDecode(assert(world.files[path]))
            for _, preset in ipairs(offStepPresets) do
                equal(saved[preset.Flag], preset.Default, preset.Flag .. " serialized value, cycle " .. cycle)
                controls[preset.Flag].Set(preset.Maximum)
            end
            enabled.Set(true)
            calls, received, toggles = {}, {}, 0
            equal(hub:LoadConfig("between_steps"), true)
            for _, preset in ipairs(offStepPresets) do
                equal(controls[preset.Flag].Get(), preset.Default, preset.Flag .. " restored value, cycle " .. cycle)
                equal(received[preset.Flag], preset.Default, preset.Flag .. " restored callback value")
                equal(calls[preset.Flag], 1, preset.Flag .. " restored callback count")
                local percent = (preset.Default - preset.Minimum) / (preset.Maximum - preset.Minimum)
                near(find(controls[preset.Flag].Frame, "Fill").Size.X.Scale, percent, "restored slider fill")
            end
            equal(enabled.Get(), false, "config must fall back to Set for other controls")
            equal(toggles, 1, "fallback setter callback count")
            equal(hub:SaveConfig("between_steps"), true)
            for _, preset in ipairs(offStepPresets) do equal(calls[preset.Flag], 1, "saving callbacks") end
            equal(toggles, 1)
        end
    end)

    test("missing, malformed and partially invalid configs do not corrupt controls", function()
        local world, hub = fixture()
        local tab, calls = hub:CreateTab("Config failures"), 0
        local toggle = tab:AddToggle("Enabled", true, function() calls += 1 end, "enabled")
        local color = tab:AddColorPicker("Tint", Mock.Color3.new(1, 0, 0), function() calls += 1 end, "tint")
        equal(hub:LoadConfig("missing"), false)
        world.files["potassium_hub/configs/UiTests/broken.json"] = "{broken"
        equal(hub:LoadConfig("broken"), false)
        world.files["potassium_hub/configs/UiTests/partial.json"] = '{"enabled":"bad","unknown":true,"tint":{"__type":"Color3","r":"bad","g":0,"b":0}}'
        equal(hub:LoadConfig("partial"), true)
        equal(toggle.Get(), true)
        colorEqual(color.Get(), Mock.Color3.new(1, 0, 0))
        equal(calls, 0)
        local originalWrite = world.env.writefile
        world.env.writefile = function() error("simulated write failure") end
        equal(hub:SaveConfig("unwritable"), false)
        world.env.writefile = nil
        equal(hub:SaveConfig("unavailable"), false)
        world.env.writefile = originalWrite
        world.env.readfile = function() error("simulated read failure") end
        equal(hub:LoadConfig("partial"), false)
    end)

    test("autosave runs on scheduled intervals and stops on disable and destroy", function()
        local world, hub = fixture()
        hub:CreateTab("AutoSave"):AddToggle("Enabled", true, nil, "enabled")
        local path = "potassium_hub/configs/UiTests/autosave.json"
        local function writes()
            local count = 0
            for _, write in ipairs(world.writes) do if write.Path == path then count += 1 end end
            return count
        end
        hub:AutoSave(true, 1)
        world:advance(0)
        world:advance(0.99)
        equal(writes(), 0)
        world:advance(0.02)
        equal(writes(), 1)
        hub:AutoSave(false)
        world:advance(3)
        equal(writes(), 1)
        hub:AutoSave(true, 1)
        world:advance(0)
        world:advance(1)
        equal(writes(), 2)
        hub:Destroy()
        world:advance(10)
        equal(writes(), 2)
    end)

    test("notifications expire asynchronously and keep at most three live toasts", function()
        local world, hub = fixture()
        hub:Notify("First", "Body", 2)
        local first = find(hub.ToastLayer, "Notification")
        assert(not first._destroyed, "task.delay must not expire notifications synchronously")
        world:advance(1)
        equal(#hub.ToastLayer:GetChildren(), 1)
        world:advance(1.01)
        equal(#hub.ToastLayer:GetChildren(), 0)
        assert(first._destroyed)
        for index = 1, 5 do hub:Notify("Message " .. index, "Body", 3) end
        equal(#hub.ToastLayer:GetChildren(), 3)
        world:advance(3.01)
        equal(#hub.ToastLayer:GetChildren(), 0)
    end)

    test("callback errors are reported and leave controls usable", function()
        local world, hub = fixture()
        local calls = 0
        local control = hub:CreateTab("Callback failure"):AddToggle("Error", false, function()
            calls += 1
            error("test callback error")
        end, "error")
        world:click(find(control.Frame, "Toggle"))
        equal(control.Get(), true)
        equal(calls, 1)
        equal(#world.warnings, 1)
        equal(#hub.ToastLayer:GetChildren(), 1)
        control.Set(false)
        equal(control.Get(), false)
        equal(calls, 2)
    end)

    test("responsive layout changes columns and stays within simulated viewport bounds", function()
        local world, hub = fixture({ Width = 1400, Height = 900 })
        local tab = hub:CreateTab("Responsive")
        local first = tab:AddSection("First").Parent
        local toggle = tab:AddToggle("A long label that should remain readable", true, nil, "enabled", { Description = "A long description that wraps across multiple lines as the viewport narrows." })
        local second = tab:AddSection("Second").Parent
        local slider = tab:AddSlider("Amount", 0, 10, 5, nil, "amount")
        tab:AddSection("Third")
        tab:AddParagraph("Details", string.rep("wrapped text ", 15))
        equal(first.Position.X.Offset, 0)
        assert(second.Position.X.Offset > 0, "wide viewport should use two section columns")
        for _, size in ipairs({ { 390, 844 }, { 240, 220 }, { 1280, 720 } }) do
            world:resize(size[1], size[2])
            local width, height = hub.Main.Size.X.Offset * hub.UIScale.Scale, hub.Main.Size.Y.Offset * hub.UIScale.Scale
            assert(width <= size[1] - 15 and height <= size[2] - 15, "root must fit the viewport")
            assert(hub.Main.Position.X.Offset - width / 2 >= 7, "root left bound")
            assert(hub.Main.Position.Y.Offset - height / 2 >= 7, "root top bound")
            if size[1] < 960 then equal(second.Position.X.Offset, 0, "narrow viewport should use one section column") end
            equal(toggle.Get(), true)
            equal(slider.Get(), 5)
            assert(tab.Page.CanvasSize.Y.Offset > 0)
        end
    end)

    test("camera replacement rebinds viewport events and disconnects the previous camera", function()
        local world, hub = fixture()
        local original = world.services.Workspace.CurrentCamera
        local camera = world.Instance.new("Camera")
        camera.ViewportSize = Mock.Vector2.new(500, 600)
        world.services.Workspace.CurrentCamera = camera
        local width = hub.Main.Size.X.Offset
        assert(width < 600)
        original.ViewportSize = Mock.Vector2.new(1400, 900)
        equal(hub.Main.Size.X.Offset, width, "old camera should have no live layout listener")
        camera.ViewportSize = Mock.Vector2.new(1200, 900)
        assert(hub.Main.Size.X.Offset > width)
    end)

    test("mouse window dragging is clamped and releases without later movement", function()
        local world, hub = fixture()
        local handle = find(hub.Main, "DragHandle")
        local held = world:input("MouseButton1", nil, 100, 100)
        handle.InputBegan:Fire(held)
        world.services.UserInputService.InputChanged:Fire(world:input("MouseMovement", nil, 10000, 10000))
        local width, height = hub.Main.Size.X.Offset * hub.UIScale.Scale, hub.Main.Size.Y.Offset * hub.UIScale.Scale
        assert(hub.Main.Position.X.Offset + width / 2 <= world.viewport.X - 7)
        assert(hub.Main.Position.Y.Offset + height / 2 <= world.viewport.Y - 7)
        world.services.UserInputService.InputEnded:Fire(held)
        local stopped = hub.Main.Position
        world.services.UserInputService.InputChanged:Fire(world:input("MouseMovement", nil, -10000, -10000))
        equal(hub.Main.Position, stopped)
    end)

    test("window touch dragging survives an unrelated finger being released", function()
        local world, hub = fixture({ TouchEnabled = true })
        local handle = find(hub.Main, "DragHandle")
        local held = world:input("Touch", nil, 100, 100)
        handle.InputBegan:Fire(held)
        held.Position = Mock.Vector3.new(110, 100, 0)
        world.services.UserInputService.InputChanged:Fire(held)
        local prior = hub.Main.Position.X.Offset
        local other = world:input("Touch", nil, 900, 900)
        world.services.UserInputService.InputChanged:Fire(other)
        equal(hub.Main.Position.X.Offset, prior, "an unrelated finger must not move the window")
        world.services.UserInputService.InputEnded:Fire(other)
        held.Position = Mock.Vector3.new(120, 100, 0)
        world.services.UserInputService.InputChanged:Fire(held)
        equal(hub.Main.Position.X.Offset, prior + 10, "releasing an unrelated finger must not end the active drag")
        world.services.UserInputService.InputEnded:Fire(held)
    end)

    test("replacing a hub runs old unload hooks and disconnects old service listeners", function()
        local world, first, library = fixture()
        local hooks, calls = 0, 0
        local old = first:CreateTab("Old"):AddToggle("Old", false, function() calls += 1 end, "old")
        first:OnUnload(function() hooks += 1 end)
        first:AutoSave(true, 1)
        first:Notify("Pending", "Must be cancelled", 30)
        local oldScreen, previousConnections = first.ScreenGui, table.clone(first.Connections)
        world:advance(0)
        local second = library.new({ Title = "Replacement", ConfigFolder = "Replacement", Animations = false })
        table.insert(fixtures, { World = world, Hub = second })
        equal(hooks, 1)
        assert(oldScreen._destroyed)
        equal(#world:liveScreens(), 1)
        for _, connection in ipairs(previousConnections) do equal(connection.Connected, false) end
        old.Set(true)
        equal(calls, 0)
        first:Destroy()
        equal(hooks, 1)
        world:press("RightControl")
        equal(second.Visible, false)
        world:advance(31)
        assert(not world.files["potassium_hub/configs/UiTests/autosave.json"], "replaced hub must not autosave")
        second:Destroy()
        equal(world:serviceConnectionCount(), 0)
    end)

    test("reloading the module also cleans up the previous hub and legacy ScreenGui", function()
        local world, first = fixture()
        local hooks = 0
        first:OnUnload(function() hooks += 1 end)
        local second = loadUI(world.env).new({ Animations = false })
        table.insert(fixtures, { World = world, Hub = second })
        equal(hooks, 1)
        equal(#world:liveScreens(), 1)
        second:Destroy()
        local legacy = world.Instance.new("ScreenGui", world.services.CoreGui)
        world.shared._LiquidGlassUIInstance = legacy
        local third = loadUI(world.env).new({ Animations = false })
        table.insert(fixtures, { World = world, Hub = third })
        assert(legacy._destroyed)
        equal(#world:liveScreens(), 1)
    end)

    test("unload is idempotent and cancels callbacks, popups, timers and global input", function()
        local world, hub = fixture(nil, { Animations = true })
        local hooks, calls = 0, 0
        local tab = hub:CreateTab("Cleanup")
        local toggle = tab:AddToggle("Toggle", false, function() calls += 1 end, "toggle")
        local color = tab:AddColorPicker("Tint", Mock.Color3.new())
        world:click(find(color.Frame, "Color"))
        hub:OnUnload(function() hooks += 1 error("test hook error") end)
        hub:OnUnload(function() hooks += 1 hub:Unload() end)
        hub:Notify("Pending", "Delayed removal", 30)
        hub:AutoSave(true, 1)
        world:advance(0)
        local screen, descendants = hub.ScreenGui, hub.ScreenGui:GetDescendants()
        local connections = table.clone(world.connections)
        hub:Unload()
        hub:Destroy()
        equal(hooks, 2)
        equal(hub.ScreenGui, nil)
        equal(#world:liveScreens(), 0)
        equal(world:serviceConnectionCount(), 0)
        assert(screen._destroyed)
        for _, descendant in ipairs(descendants) do assert(descendant._destroyed, "undestroyed UI descendant") end
        for _, connection in ipairs(connections) do equal(connection.Connected, false, "unload event connection") end
        toggle.Set(true)
        world:press("RightControl")
        world:press("End")
        world:advance(31)
        equal(calls, 0)
        equal(hooks, 2)
        equal(hub:SaveConfig("after_unload"), false)
        equal(hub:LoadConfig("after_unload"), false)
        equal(next(world.files), nil, "no delayed config writes after teardown")
    end)

    test("panic key unloads the mounted UI through the global input event", function()
        local world, hub = fixture()
        local hooks = 0
        hub:OnUnload(function() hooks += 1 end)
        world:press("End")
        equal(hooks, 1)
        equal(hub.ScreenGui, nil)
        equal(#world:liveScreens(), 0)
        equal(world:serviceConnectionCount(), 0)
        world:press("End")
        equal(hooks, 1)
    end)

    test("standalone showcase loads locally and its preview controls save, restore and unload", function()
        local world, _, library = fixture()
        world.shared.PotassiumUI = library
        local hub = loadDemo(world.env)
        table.insert(fixtures, { World = world, Hub = hub })
        equal(world.shared.PotassiumUIDemo, hub)
        equal(#world:liveScreens(), 1)
        world:advance(0)
        equal(#world.requests, 0, "local UI override must avoid HTTP")
        for _, flag in ipairs({ "PreviewOverlay", "PreviewAssist", "PreviewFlight" }) do
            assert(favoriteButtons(hub)[flag], "showcase favorite " .. flag)
        end
        world:click(favoriteButtons(hub).PreviewOverlay)
        equal(hub.Flags.PreviewOverlay.Get(), false)
        equal(hub.Status.Text, "Preview overlay disabled")
        local profileField = find(hub.Flags.PreviewProfile.Frame, "Input")
        profileField:CaptureFocus()
        profileField.Text = "offline_demo"
        profileField:ReleaseFocus(true)
        local function action(caption)
            for _, candidate in ipairs(hub.ScreenGui:GetDescendants()) do
                if candidate:IsA("TextButton") and candidate:FindFirstChild("Caption") and candidate.Caption.Text == caption then
                    return candidate
                end
            end
            error("missing showcase action " .. caption)
        end
        world:click(hub.SettingsButton)
        world:click(action("Save configuration"))
        assert(world.files["potassium_hub/configs/PotassiumUIDemo/offline_demo.json"])
        hub.Flags.PreviewOverlay.Set(true)
        hub.Flags.PreviewFlightSpeed.Set(120)
        world:click(action("Load configuration"))
        equal(hub.Flags.PreviewOverlay.Get(), false)
        equal(hub.Flags.PreviewFlightSpeed.Get(), 65)
        world:click(action("Minimize"))
        equal(hub.Visible, false)
        world:click(hub.MiniPill)
        equal(hub.Visible, true)
        world:click(action("Unload interface"))
        equal(#world:liveScreens(), 0)
        equal(world:serviceConnectionCount(), 0)
        world:advance(11)
    end)

    print(string.format("UI runtime: %d passed, %d failed", passed, failed))
    assert(failed == 0, string.format("%d local UI runtime scenario(s) failed", failed))
end
