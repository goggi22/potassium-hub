-- Loader lifecycle tests use only synthetic suites below; no game files are loaded.
return function(Mock, loadLoader)
    local passed, failed, fixtures = 0, 0, {}

    local function equal(actual, expected, context)
        assert(actual == expected, (context or "unexpected loader state") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end

    local function suiteSource(beforeReturn, cleanupMethod)
        return [[
local env = getgenv()
local record = env.LoaderRecord
record.Started += 1
local gui = Instance.new("ScreenGui")
gui.Name = "FixtureSuiteUI"
gui.Parent = game:GetService("CoreGui")
record.Gui = gui
env._LiquidGlassUIInstance = gui
]] .. (beforeReturn or "") .. [[
record.Returned += 1
local suite = { Gui = gui }
suite.]] .. (cleanupMethod or "Unload") .. [[ = function(self)
    assert(self == suite, "cleanup must receive the returned suite")
    record.Cleanups += 1
    gui:Destroy()
end
record.Suite = suite
return suite
]]
    end

    local function fixture(options, source, fetchUI)
        local world = Mock.new(options)
        local record = { Started = 0, Returned = 0, Cleanups = 0, FetchStarted = 0, FetchReturned = 0 }
        world.shared.LoaderRecord = record
        if not fetchUI then world.shared.PotassiumUI = { Marker = "fixture UI override" } end
        world.shared.PotassiumSources = { ["games/universal.luau"] = source or suiteSource() }
        local controller = loadLoader(world.env)
        table.insert(fixtures, { World = world, Controller = controller })
        return world, controller, record
    end

    local function test(name, callback)
        fixtures = {}
        local success, message = xpcall(callback, debug.traceback)
        for _, entry in ipairs(fixtures) do
            local clean, problem = pcall(function()
                entry.Controller.Unload()
                entry.World:advance(10)
                for _, screen in ipairs(entry.World:liveScreens()) do screen:Destroy() end
            end)
            if not clean and success then success, message = false, "loader fixture teardown: " .. tostring(problem) end
        end
        if success then passed += 1 print("PASS loader " .. name)
        else failed += 1 print("FAIL loader " .. name .. "\n" .. tostring(message)) end
    end

    test("local override executes only the supplied synthetic suite and unloads it once", function()
        local world, controller, record = fixture()
        equal(record.Started, 0, "initialization is queued")
        world:advance(0.36)
        equal(record.Started, 1)
        equal(record.Returned, 1)
        equal(controller.ActiveSuite, record.Suite)
        equal(#world.requests, 0, "local overrides avoid HTTP")
        assert(not record.Gui._destroyed)
        equal(controller._InitThread, nil)
        equal(controller._ExecutingThread, nil)
        controller.Unload()
        controller.Unload()
        equal(record.Cleanups, 1)
        equal(controller.ActiveSuite, nil)
        assert(record.Gui._destroyed)
        equal(world:serviceConnectionCount(), 0)
        equal(controller.ExecuteRaw("games/universal.luau", "after unload"), false)
        equal(record.Started, 1)
    end)

    test("panic cancels initialization during its startup delay", function()
        local world, controller, record = fixture()
        world:advance(0)
        local thread = assert(controller._InitThread)
        equal(record.Started, 0)
        world:press("End")
        equal(controller._Unloaded, true)
        equal(world.cancelled[thread], true, "the suspended init thread must be cancelled")
        equal(controller._InitThread, nil)
        world:advance(6)
        equal(record.Started, 0, "no suite may execute after unload")
        equal(controller.ActiveSuite, nil)
        equal(world:serviceConnectionCount(), 0)
    end)

    test("panic cancels a yielding interface fetch before compiling or starting a suite", function()
        local world, controller, record = fixture(nil, nil, true)
        world.env.game.HttpGet = function(_, url)
            assert(url:find("src/ui/liquid_glass.luau", 1, true), "unexpected synthetic request")
            record.FetchStarted += 1
            world.task.wait(5)
            record.FetchReturned += 1
            return "getgenv().LoaderRecord.UIExecuted = true; return {}"
        end
        world:advance(0)
        equal(record.FetchStarted, 1)
        local thread = assert(controller._InitThread)
        world:press("End")
        equal(world.cancelled[thread], true)
        world:advance(6)
        equal(record.FetchReturned, 0)
        equal(record.UIExecuted, nil)
        equal(world.shared.PotassiumUI, nil)
        equal(record.Started, 0)
        equal(controller.ActiveSuite, nil)
    end)

    test("panic cancels an independent ExecuteRaw thread while its fetch is yielding", function()
        local world, controller, record = fixture()
        world:advance(0.36)
        world.env.game.HttpGet = function(_, url)
            assert(url:find("fixtures/yielding_fetch.luau", 1, true))
            record.FetchStarted += 1
            world.task.wait(5)
            record.FetchReturned += 1
            return suiteSource()
        end
        local worker = world.task.spawn(function() controller.ExecuteRaw("fixtures/yielding_fetch.luau", "fixture") end)
        world:advance(0)
        equal(controller._ExecutingThread, worker)
        equal(controller._InitThread, nil)
        equal(record.FetchStarted, 1)
        world:press("End")
        equal(world.cancelled[worker], true, "execution cancellation must work without an init handle")
        equal(controller._ExecutingThread, nil)
        world:advance(6)
        equal(record.FetchReturned, 0)
        equal(record.Started, 1)
        equal(record.Cleanups, 1)
        equal(controller.ActiveSuite, nil)
    end)

    test("panic cancels a yielding suite and destroys its registered interface", function()
        local world, controller, record = fixture(nil, suiteSource("task.wait(5)\n"))
        world:advance(0.36)
        equal(record.Started, 1)
        equal(record.Returned, 0)
        local thread = assert(controller._ExecutingThread)
        equal(controller._InitThread, thread)
        assert(not record.Gui._destroyed)
        world:press("End")
        equal(world.cancelled[thread], true)
        assert(record.Gui._destroyed)
        world:advance(6)
        equal(record.Returned, 0, "cancelled suite cannot return and reactivate")
        equal(controller.ActiveSuite, nil)
        equal(world:serviceConnectionCount(), 0)
    end)

    test("suite self-unload cleans the late returned Unload or Destroy result", function()
        for _, method in ipairs({ "Unload", "Destroy" }) do
            local world, controller, record = fixture(nil, suiteSource("env.PotassiumHub.Unload()\ntask.wait(0.1)\n", method))
            world:advance(0.5)
            equal(controller._Unloaded, true)
            equal(record.Returned, 1, "a running thread must not cancel itself")
            equal(record.Cleanups, 1, "the result returned after unload must be cleaned")
            equal(controller.ActiveSuite, nil, "a late result must not become the active suite")
            assert(record.Gui._destroyed)
            equal(world:serviceConnectionCount(), 0)
        end
    end)

    test("post-result guard cleans late execution when cancellation is unavailable", function()
        local world, controller, record = fixture()
        world:advance(0.36)
        world.shared.PotassiumSources["fixtures/late_result.luau"] = suiteSource("task.wait(1)\n")
        local worker = world.task.spawn(function() controller.ExecuteRaw("fixtures/late_result.luau", "late fixture") end)
        world:advance(0)
        equal(controller._ExecutingThread, worker)
        local originalCancel = world.task.cancel
        world.task.cancel = function(thread)
            if thread == worker then error("simulated unavailable cancellation") end
            originalCancel(thread)
        end
        controller.Unload()
        equal(record.Cleanups, 1, "existing active suite cleanup")
        world:advance(1.1)
        equal(record.Returned, 2, "the test must actually reach the late-result branch")
        equal(record.Cleanups, 2, "late suite cleanup")
        equal(controller.ActiveSuite, nil)
        assert(record.Gui._destroyed)
        world.task.cancel = originalCancel
    end)

    test("reloading cancels previous initialization before the replacement starts", function()
        local world, first, record = fixture()
        world:advance(0)
        local previousThread = assert(first._InitThread)
        local replacement = loadLoader(world.env)
        table.insert(fixtures, { World = world, Controller = replacement })
        equal(first._Unloaded, true)
        equal(world.cancelled[previousThread], true)
        world:advance(0.36)
        equal(record.Started, 1, "only replacement initialization may execute")
        equal(first.ActiveSuite, nil)
        equal(replacement.ActiveSuite, record.Suite)
        replacement.Unload()
        equal(record.Cleanups, 1)
        equal(world:serviceConnectionCount(), 0)
    end)

    test("place and universe registry matches resolve to synthetic local records", function()
        for _, options in ipairs({ { PlaceId = 78884249003161 }, { GameId = 10773416193 } }) do
            local world, controller, record = fixture(options)
            world.shared.PotassiumSources["games/voxel_wars.luau"] = suiteSource('record.Target = "voxel fixture"\n')
            world:advance(0.36)
            equal(record.Target, "voxel fixture")
            equal(record.Started, 1)
            equal(controller.ActiveSuite, record.Suite)
            equal(#world.requests, 0)
        end
    end)

    test("fetch, compile and runtime failures return false without replacing an active suite", function()
        local world, controller, record = fixture()
        world:advance(0.36)
        local original = controller.ActiveSuite
        equal(controller.ExecuteRaw("fixtures/missing.luau", "missing"), false)
        world.shared.PotassiumSources["fixtures/broken.luau"] = "local = invalid syntax"
        equal(controller.ExecuteRaw("fixtures/broken.luau", "broken"), false)
        world.shared.PotassiumSources["fixtures/error.luau"] = 'error("synthetic suite error")'
        equal(controller.ExecuteRaw("fixtures/error.luau", "error"), false)
        equal(controller.ActiveSuite, original)
        equal(record.Started, 1)
        equal(controller._ExecutingThread, nil)
        controller.Unload()
        equal(record.Cleanups, 1)
    end)

    test("panic ignores processed input and text focus before unloading the fixture", function()
        local world, controller, record = fixture()
        world:advance(0.36)
        world:press("End", true)
        equal(controller._Unloaded, nil)
        local input = world.Instance.new("TextBox", record.Gui)
        input:CaptureFocus()
        world:press("End")
        equal(controller._Unloaded, nil)
        input:ReleaseFocus(true)
        world:press("End")
        equal(controller._Unloaded, true)
        equal(record.Cleanups, 1)
    end)

    print(string.format("Loader runtime: %d passed, %d failed", passed, failed))
    assert(failed == 0, string.format("%d local loader runtime scenario(s) failed", failed))
end
