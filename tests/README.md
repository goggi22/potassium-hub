The local validation compiles every repository `.luau` file, including generated `dist` bundles, then executes the current shared UI, showcase and loader with the public native Luau CLI and a deterministic Roblox mock. Loader scenarios supply small synthetic suites from `tests/loader_spec.luau`; no repository game feature script is executed or embedded in the runtime harness. Python uses only the standard library.

Run from the repository root:

```powershell
python tools/check_ui.py --syntax-only
python tools/check_ui.py
```

The tools are discovered in `--luau-dir`, `LUAU_DIR`, `PATH`, or the temp cache. If they are absent, obtain the latest public release explicitly:

```powershell
python tools/check_ui.py --download-luau
```

The downloader first inspects local availability, queries `https://api.github.com/repos/luau-lang/luau/releases/latest`, selects the platform archive from that response, verifies its SHA-256 digest when supplied by GitHub, and extracts only `luau` and `luau-compile`. Binaries and generated scripts stay under `%TEMP%/opencode/`, outside the repository. Subsequent checks run offline.

Validation on 2026-12-11 used Luau `0.749`. To select an existing installation explicitly, replace `C:\Tools\Luau` below with the directory containing `luau.exe` and `luau-compile.exe`:

```powershell
python tools/check_ui.py --luau-dir 'C:\Tools\Luau'
python tools/check_ui.py --syntax-only --luau-dir 'C:\Tools\Luau'
```

Each source file is compiled with the equivalent of:

```powershell
& 'C:\Tools\Luau\luau-compile.exe' --null '.\src\ui\liquid_glass.luau'
```

To retain and rerun the exact generated runtime script:

```powershell
python tools/check_ui.py --keep-bundle
& 'C:\Tools\Luau\luau.exe' '<Runtime bundle path printed by check_ui.py>'
```

The bundle is also retained automatically after a runtime failure. Compiler and runner failures return a nonzero process exit code. `--syntax-only` does not execute any Luau source. `--keep-bundle` retains one text script containing the mock, unchanged shared UI, showcase and loader sources, and the scenarios. UI and loader scenarios both run even if one group fails.

The runtime scenarios cover:

- Public UI exports, construction, section membership, flags, all six stateful controls, and no construction callbacks.
- Setter normalization, invalid values, slider bounds and steps, and exactly one callback for each accepted action.
- Exact slider restoration for Voxel Wars defaults `0.28` (range `0.05–1`, step `0.05`) and `55` (range `50–120`, step `2`), repeated JSON round trips without step drift, finite-value validation and clamping, and pointer input continuing to snap.
- Button activation, toggle label hits, mouse and touch slider dragging, keyboard slider input, and release handling.
- Hover exit restoring the current toggle and color swatch colors without callbacks.
- Dropdown selection, popup replacement, scrolling, overlay dismissal, Escape, and tab navigation.
- Caller-owned dropdown options remaining independent of the control; option replacement preserving valid selections and calling back once when the selection changes or clears.
- Text input commits and focus guards; keybind capture, cancellation, reserved keys and config strings.
- Legacy `"None"` keybinds becoming `Enum.KeyCode.Unknown` through defaults, setters and config load, with one callback per update.
- Color hex input and channel dragging; repeated popup disposal and connection cleanup.
- Color picker scrolling in `220 x 120` and `220 x 100` viewports, including bringing hex input into view and changing a channel through the scrolled content.
- Favorite selection, state synchronization and repeated dock rebuilding without retained event connections.
- Actual JSON serialization and restoration of booleans, numbers, strings, enum names and color records through virtual files; malformed data and file failures.
- Autosave timing, cancellation, asynchronous notification expiry, toast limits and callback error reporting.
- Completed tasks releasing their handles, pending tasks cancelling on unload, and popup disposal cancelling descendant tweens.
- All 64 padded marble atlas cells, the eight second loop, and the static cell used when animation is disabled.
- Responsive section columns, root bounds at several viewport sizes, camera replacement and clamped window dragging.
- Modal cursor-release visibility following menu visibility; actual minimized-pill bounds after resizing, drag release not restoring the menu, and the next tap remaining usable.
- Complete caption and description measurements growing and shrinking rows even when visible `TextBounds` remain clipped to one line, with following controls moving to fit the full text.
- Actual `FontFace`, content width, text and `TextSize` reaching `GetTextBoundsParams`; successful measurements being cached and invalidated when those inputs change.
- Delayed measurements staying owned by the hub while TextService yields, stale results being ignored, and parameter objects being destroyed on invalidation, row disposal and unload.
- Measurement API failures retaining usable fallback layout and later text changes recovering actual-font measurement.
- Font descriptors being written with strict parent-directory checks when source assets come from a local root, and complete text being remeasured after loaded fonts are applied.
- Previous-instance cleanup across constructors and module reloads, legacy GUI removal, unload hooks, panic input, idempotent teardown, timer cancellation and disconnected global events.
- Standalone showcase construction with the local UI override, favorite state, profile input, config save and restore, minimize and unload actions.

The loader scenarios separately verify successful local suite execution, one-time cleanup, panic focus guards, place and universe routing, and fetch/compile/runtime failures. They cancel initialization during the startup delay and a yielding UI fetch, cancel a separate execution thread during a yielding suite fetch, and cancel a suite that has mounted a test GUI and then yielded. Additional scenarios replace a pending loader and verify that a suite returning after self-unload is cleaned up through either `Unload` or `Destroy`. A simulated cancellation failure exercises the post-result guard: a late return is cleaned up and cannot become the active suite.

`roblox_mock.luau` simulates instance parenting, descendants, attributes, property signals, GUI events, connection disposal, the services used by this UI, Roblox value types, JSON and executor file APIs. Files exist only in a Lua table. HTTP fails by default; selected loader tests replace it with functions returning synthetic source after virtual waits. No real HTTP request occurs. Custom asset support is absent by default so UI font and image fallbacks run without network requests. Asset scenarios use in-memory fixture bytes to exercise transport and image-rectangle properties; they do not decode real images or fonts. Scroll position offsets child geometry.

Text measurement is separate from label rendering bounds. The mock's `GetTextBoundsAsync` checks its `GetTextBoundsParams`, records a snapshot of the requested text, font, width and size, and calculates a complete wrapped height independently of the label's current height. Scenarios can supply different full-text bounds, delays and API failures through `world.measureText`. Visible `TextBounds` can remain fixed at a single line throughout, reproducing the clipping that made them unsuitable for measuring complete content. Request records expose the caller thread and parameter object so scenarios can verify ownership during a yield, invalidation, stale completion and cleanup. These deterministic fixture metrics test measurement behavior; they are not real font rasterization.

`task.spawn`, `task.defer` and `task.delay` are queued until a scenario advances virtual time. `task.wait` yields its coroutine, periodic tasks repeat, cancelled tasks never resume, and delayed notifications cannot destroy UI while a constructor is still running. Event callbacks run synchronously. Tween goals apply immediately; completion signals are scheduled for the tween duration.

These checks establish local state, event behavior, loader lifecycle and resource cleanup. The mock approximates text bounds and absolute geometry; it does not render, apply a complete Roblox layout engine, interpolate tweens, validate every Roblox property or emulate engine event ordering. The modal regression verifies the button's properties and effective visibility, while actual camera cursor release still requires a client. Visual fidelity, real font/image decoding, clipping, hit testing, gamepad behavior, native executor task scheduling and actual device input also require a Roblox client review. No live Potassium connection, injection, gameplay action, publishing or commit is part of this validation.
