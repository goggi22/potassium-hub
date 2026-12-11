# Potassium Hub

A shared Luau interface for all 13 Potassium experience suites. The floating design uses monochrome cards, Inter typography, Lucide icons, an animated marble navigation bar and a compact favorites dock. Existing suite settings, callbacks and config formats remain supported.

## Run in Roblox

Run the loader through a compatible Luau executor:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/goggi22/potassium-hub/main/loader.luau"))()
```

The loader detects the current universe/place, loads the shared interface and starts the matching suite. Other experiences use the Universal suite. The entry point fetches the current sources and resources from `main`.

## Preview the interface

![Potassium floating interface in the browser design preview](assets/preview/desktop.png)

The browser design preview was checked at 1296 x 886 and 390 x 820. See the [desktop capture](assets/preview/desktop.png) and [narrow-screen capture](assets/preview/mobile.png). These captures show the separate browser preview; final ScreenGui rendering requires a Roblox client.

<details>
<summary>Narrow-screen preview (390 x 820)</summary>

![Potassium floating interface in a narrow browser viewport](assets/preview/mobile.png)

</details>

Clone this repository, then run the following commands from its root with Python 3.10 or newer. Open [the interactive design preview](examples/preview.html) through a local web server:

```powershell
python -m http.server 8765 --bind 127.0.0.1 --directory .
```

Then visit `http://127.0.0.1:8765/examples/preview.html`. This page shows the layout and control interactions in a browser. The Roblox implementation is [src/ui/liquid_glass.luau](src/ui/liquid_glass.luau).

## Local Roblox bundles

For a Roblox UI showcase, build the standalone script:

```powershell
python tools/bundle_ui.py
```

Run the resulting `dist/potassium-ui-demo.luau` in Roblox through a compatible Luau executor. It embeds the UI and reference resources and changes only preview settings. Its controls demonstrate toggles, fractional sliders, dropdowns, RGB/hex color selection, input, key assignment, favorites and config profiles.

To build the current local hub with every migrated suite:

```powershell
python tools/bundle_ui.py --target hub
```

The output is `dist/potassium-hub.luau`. This bundle includes the current local scripts and the same resources; it resolves the current universe/place with the existing game registry. Generated bundles stay in ignored `dist/`; rebuild them after changing sources or resources.

## Layout and controls

- Floating navigation displays the tabs provided by the current suite. Overflow tabs scroll horizontally.
- Sections form cards in two columns on larger windows, and one scrolling column on narrow screens.
- The bottom dock controls up to three favorite toggles. It shares state with the full settings, so profile loads and dock clicks stay synchronized.
- Drag the title/status area to move the workspace. The minimized pill restores the menu and can be dragged independently.
- The menu toggle key is supplied by each suite. The demo uses `RightControl`. `End` unloads; focused text fields ignore global shortcuts.
- Sliders accept mouse and touch dragging, plus left/right input when selected. Key assignment reserves the menu and unload keys.
- Dropdowns and pickers render above the cards and follow the current viewport bounds after resizing.

The original `liquid_glass.luau` import path remains supported. Every suite now uses this shared implementation; independent gameplay overlays remain under the suite's cleanup ownership.

## Shared API

```lua
local UI = getgenv().PotassiumUI
    or loadstring(game:HttpGet("https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"))()

local Hub = UI.new({
    Title = "POTASSIUM",
    Subtitle = "Current session",
    ConfigFolder = "MySuite",
    Keybind = Enum.KeyCode.RightControl,
    PanicKey = Enum.KeyCode.End,
    Favorites = {"Overlay"},
})

local Visuals = Hub:CreateTab("Visuals")
Visuals:AddSection("Player overlay")
local enabled = Visuals:AddToggle("Enable visuals", false, function(value)
    print(value)
end, "Overlay", {Favorite = true, ShortLabel = "Visuals"})

Visuals:AddSlider("Opacity", 0, 1, 0.8, function(value)
    print(value)
end, "Opacity", {Step = 0.01})

Hub:SaveConfig("default")
Hub:LoadConfig("default")
Hub:OnUnload(function()
    -- Disconnect the suite's own connections and restore its resources here.
end)
```

The existing `CreateTab`, `AddSection`, `AddButton`, `AddToggle`, `AddSlider`, `AddDropdown`, `Notify`, `Toggle`, `SaveConfig`, `LoadConfig`, `AutoSave`, `OnUnload`, `Unload` and `Destroy` calls remain supported.

Additional methods:

| Method | Behavior |
| --- | --- |
| `tab:AddLabel(text)` | Returns a TextLabel for live status updates. |
| `tab:AddParagraph(title, body)` | Adds wrapped supporting text. |
| `tab:AddInput(label, default, callback, flag)` | Text input with a persistent flag. |
| `tab:AddKeybind(label, defaultKey, callback, flag)` | Assigns an Enum.KeyCode and persists its name. |
| `tab:AddColorPicker(label, defaultColor, callback, flag)` | RGB channels and hex input. |
| `tab:Select()` | Selects the tab. |
| `hub:SetVisible(bool)` | Shows the workspace or restore pill. |
| `hub:SetStatus(text)` | Updates the session label. |
| `hub:SetFavorites(flags)` | Rebuilds the dock with those toggle flags. |

Value controls return `Set`, `Get` and `Frame`. Construction does not invoke the callback. User changes and `Set(value)` invoke it. Slider options are the seventh argument and support `Step`, `Suffix`, `Description`; toggle options are the fifth argument and support `Description`, `Favorite`, `ShortLabel`.

Sliders also expose `SetExact(value)` for restoring existing values between pointer steps. It clamps finite values to the range and invokes the callback once. Profile loading uses it automatically, so defaults such as `0.28` with a `0.05` step remain exact. Legacy keybind strings such as `"None"` restore as `Enum.KeyCode.Unknown`.

Common profiles retain `potassium_hub/configs/<ConfigFolder>/<profile>.json`. Suites with their own profile storage keep their existing file paths and schemas. Key and color values use explicit JSON-compatible representations. Invalid profile names are rejected.

## Reference resources

[assets/reference/manifest.json](assets/reference/manifest.json) records font/image hashes, Unicode mappings, animation rectangles and provenance.

- `marble.png` contains the original 558 by 50 RGBA pixels.
- `marble-loop.png` contains 64 frames over eight seconds, with padded cells to prevent adjacent-frame sampling.
- Inter Regular, Medium and Semibold, plus the Lucide subset, are bundled with their licenses.
- The UI uses `getcustomasset` and file helpers when available. Built-in Roblox fonts and plain control labels remain available if resource loading fails.
- `PotassiumAssets` supplies resource bytes for offline bundles. `PotassiumAssetRoot` supplies local files; `PotassiumAssetBaseURL` overrides remote resource URLs.

The committed resources are ready to use. Optional regeneration and comparison against the original reference require NumPy, Pillow and fontTools:

```powershell
python -m pip install numpy Pillow fontTools
python tools/build_reference_assets.py --reference-dir 'C:\path\to\reference' --imgui-assets 'C:\path\to\Imgui\assets' --check
```

Replace both paths with your reference source locations. `--reference-dir` must contain `menu_fonts.hpp`, `reference_ui.hpp`, `menu_marble_data.hpp`, `menu_marble.cpp` and `menu_licenses/`. `--imgui-assets` must contain `source/marble.pgm` and `shaders/marble.hlsl`. These original inputs are outside this repository and are required even with `--check`. That mode reconstructs and compares the generated files without writing them; remove `--check` to regenerate the resources.

## Suites

| Experience | Module |
| --- | --- |
| Voxel Wars | [voxel_wars.luau](games/voxel_wars.luau) |
| Flick | [flick.luau](games/flick.luau) |
| Jump To Steal Baddies | [steal_baddies.luau](games/steal_baddies.luau) |
| Lucky Islands | [lucky_islands.luau](games/lucky_islands.luau) |
| Towers of Fortune | [towers_of_fortune.luau](games/towers_of_fortune.luau) |
| Fling Arena | [fling_arena.luau](games/fling_arena.luau) |
| Texas Granny | [texas_granny.luau](games/texas_granny.luau) |
| Khrushchyovka | [khrushchyovka.luau](games/khrushchyovka.luau) |
| 1.8 Kit PVP | [kit_pvp_1_8.luau](games/kit_pvp_1_8.luau) |
| Kit PVP FFA | [kit_pvp_ffa.luau](games/kit_pvp_ffa.luau) |
| Lucky Block Race | [lucky_block_race.luau](games/lucky_block_race.luau) |
| Sword Vs Platforms | [sword_vs_platforms.luau](games/sword_vs_platforms.luau) |
| Universal | [universal.luau](games/universal.luau) |

Universe/place detection remains in [loader.luau](loader.luau).

## Verification

With the native Luau CLI available, rebuild both bundles and run the checks:

```powershell
python tools/bundle_ui.py
python tools/bundle_ui.py --target hub
python tools/check_ui.py
```

If the CLI is absent, use `python tools/check_ui.py --download-luau` to download the public release explicitly, or pass `--luau-dir` to use an existing installation. The bundle builder and Luau check runner use only Python's standard library. See [tests/README.md](tests/README.md) for tool discovery and scenario details. Reference resource regeneration has the additional requirements described above.

Validation on 2026-12-11 with Luau 0.749 passed:

- All 22 Luau files compiled, including both generated bundles.
- All 52 shared UI scenarios and 11 synthetic loader scenarios passed.
- All 10 reference resource files passed hash and content checks, including 64 distinct padded animation frames.
- The browser preview passed desktop and narrow-screen interaction checks without console errors.

The native Luau checks exercise the shared UI against simulated Roblox services. They verify UI state, complete wrapped-text measurement, exact profile restoration, loader cancellation and resource cleanup. Browser checks inspect the separate design preview. These checks do not execute the repository's gameplay scripts. Live Roblox/Potassium validation was unavailable; final ScreenGui rendering and behavior in the client remain unverified.
