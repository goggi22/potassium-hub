# Potassium floating interface

## Scope

Replace the Sakura presentation with the reference menu's floating monochrome navigation, marble material, section cards and compact dock. Keep suite feature logic, config keys and cleanup behavior. Use Roblox ScreenGui controls with pointer, keyboard and touch input.

## Work

- [x] Inspect upstream UI and all suite entry points.
- [x] Implement the shared UI and portable marble assets.
- [x] Move all 13 suite windows onto the shared component API.
- [x] Build a standalone UI demo and local test bundle.
- [x] Verify Luau syntax, interactions, responsive layout, configs and teardown.
- [x] Review the final diff and document local use and verification limits.

## Shared component contract

`src/ui/liquid_glass.luau` keeps its existing import path and `.new(config)` entry point. Existing `CreateTab`, `AddSection`, `AddToggle`, `AddSlider`, `AddDropdown`, `AddButton`, `Notify`, `Toggle`, `SaveConfig`, `LoadConfig`, `AutoSave`, `OnUnload`, `Unload` and `Destroy` remain supported.

Additional controls: `AddLabel(text)`, `AddParagraph(title, body)`, `AddInput(label, default, callback, flag)`, `AddKeybind(label, defaultKey, callback, flag)`, `AddColorPicker(label, defaultColor, callback, flag)`. Toggles, sliders, dropdowns, inputs, keybinds and colors return `{ Set, Get, Frame }`; callbacks run on user changes and `Set`, not on construction. Slider arguments remain `(label, min, max, default, callback, flag, options)`; optional `options` supports `Step`, `Suffix`, `Description`. Toggle options are the fifth argument, with `Description` and `Favorite`. `AddSection` starts a card in the tab; subsequent rows join it. `AddLabel` returns a TextLabel and `AddButton` returns a TextButton. `tab.Page` is the scrolling content, `tab:Select()` selects it. `Hub.Flags` is a flag map. `Hub.Main`, `Hub.Shadow`, `Hub.ScreenGui`, `Hub.MiniPill`, `Hub.Connections` remain exposed. `Hub:SetVisible(bool)`, `Hub:SetStatus(text)`, `Hub:SetFavorites(flags)` are also available.

Slider `SetExact(value)` restores finite values between pointer steps without changing the step used for input. `LoadConfig` uses it when available. Legacy keybind `"None"` becomes `Enum.KeyCode.Unknown`. Dropdown `SetOptions` copies options and invokes its callback once when the current selection changes.

Suite migrations should load `getgenv().PotassiumUI` when supplied locally, otherwise fetch the shared library from the same repository with the existing timestamp cache bust. Only presentation blocks change. Preserve each suite's prior config persistence and call cleanup from `Hub:OnUnload`. Do not start or change gameplay behavior as part of a UI migration.

## Validation

All 13 suite entry points use the shared implementation. Demo and hub bundles are generated from the repository sources and resources under ignored `dist/`.

The browser preview was checked at 1296 x 886 and in a 390 x 820 embedded viewport. The desktop uses two columns; the narrow viewport uses one scrolling column without horizontal overflow. Checks included tab navigation, toggles and synchronized dock state, dropdown selection, RGB/hex editing, key assignment, keyboard slider changes, profile save/load and minimize/restore. Inter, Lucide and the marble atlas loaded locally. Publication captures are retained in `assets/preview/desktop.png` and `assets/preview/mobile.png`.

Final local validation on 2026-12-11: all 22 Luau files compiled, including both regenerated bundles; 52 shared UI scenarios and 11 synthetic loader scenarios passed. The additional FPS presentation diagnostic passed all 61 controls across Flick, Voxel Wars and Towers of Fortune, including exact config reset and legacy keybind refresh. Reference validation verified all 10 asset files, hashes and padded animation cells. `git diff --check` passed. Full-text measurement now uses asynchronous cached bounds with the actual font, independent of visible label clipping; regressions cover stale results, cancellation and parameter cleanup.

Roblox and Potassium were unavailable for live validation. Native Luau uses simulated services and synthetic loader suites; it does not establish final ScreenGui rendering, cursor behavior in the actual camera, executor scheduling or gameplay behavior.
