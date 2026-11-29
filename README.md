# 🌸 Potassium Hub

<div align="center">

![Potassium Hub Banner](assets/icon.png)

**The Premier High-Performance Luau Experience Suite for the Potassium Executor**

[![Luau](https://img.shields.io/badge/Language-Luau-F4A7C4?style=for-the-badge&logo=lua&labelColor=24191F)](https://luau-lang.org/)
[![Platform](https://img.shields.io/badge/Platform-Potassium%20v3.0-6C314C?style=for-the-badge&labelColor=24191F)](https://github.com/goggi22/potassium-hub)
[![Design](https://img.shields.io/badge/Design-Sakura%20Rose%20%C3%97%20MD3-F4A7C4?style=for-the-badge&labelColor=24191F)](#-visual-language--architecture)
[![Config](https://img.shields.io/badge/Config-JSON%20Persistence-FCDEEA?style=for-the-badge&labelColor=24191F)](#-integrated-config-manager)
[![Games](https://img.shields.io/badge/Supported%20Games-12%2B%20Titles-91DCB9?style=for-the-badge&labelColor=24191F)](#-supported-experiences)
[![Status](https://img.shields.io/badge/Status-Live%20Verified-brightgreen?style=for-the-badge&labelColor=24191F)](#)

</div>

---

## 🚀 Quick Execution

Run the one-line universe-aware master loader directly inside Potassium:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/goggi22/potassium-hub/main/loader.luau"))()
```

> **Smart Universe & Place Auto-Detection**: The loader inspects both `game.GameId` (Universe ID) and `game.PlaceId` on launch with zero client-side caching. If you are inside a supported experience, match instance, or sub-place, it boots that game's tailored **Sakura Rose MD3** suite automatically with a toast notification. If unsupported, it seamlessly mounts the **Universal Engine**.

---

## 🎮 Supported Experiences

| Experience | Universe / Place ID | Status | Key Features |
| :--- | :---: | :---: | :--- |
| **[Voxel Wars](games/voxel_wars.luau)** | `10773416193`<br>`78884249003161` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Smooth Aimbot + Silent Aim (`VoxelSend`), No Recoil (`GunRecoil`), No Spread, Granular Player & BotRig ESP (`Protected` shield aware), No Smoke, Fullbright, Speed/Jump |
| **[[FPS] Flick](games/flick.luau)** | `8795154789`<br>`136801880565837` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Camera Aim Assist (LOS + FOV + Bots), No Recoil (`CameraHandler`), Granular ESP (Chams, Names, HP, Weapon, Distance), Fullbright, Anti-AFK |
| **[Jump To Steal Baddies!](games/steal_baddies.luau)** | `10769344844`<br>`121362092826008` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Auto-Collect, Auto-Steal Baddies (Rarity Whitelist), Anti-Lasers, Obby Tier Teleports (up to Infinity $Y=7590$), Noclip, 3D Fly, Config Save |
| **[Lucky Islands](games/lucky_islands.luau)** | `6265007289`<br>`18134283205` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Auto Lucky Block, Auto Loot Vacuum, Dynamic Anti-Void, Kill Aura, 3D ESP, Sakura Rose MD3 UI |
| **[Towers of Fortune](games/towers_of_fortune.luau)** | `3724395896` / `10773001670`<br>`108114331578868` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | 100% Anti-KB, 0.02s InstaBreak, Drop Vacuum, Smart Dynamic Anti-Void, Server Packet Aura, SafeWalk |
| **[Fling Arena 💥](games/fling_arena.luau)** | `10772462583`<br>`117273975798730` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | High-Res Lucide Icons, Fling Assist, Auto-Dodge, Arena Wallhack, Anti-Fling Shield |
| **[Texas Granny](games/texas_granny.luau)** | `6625841029`<br>`99507719593544` / `128897979987102` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Granny & Item ESP, Trap Disarmer, Objective Autowalker, Speed & Jump Booster |
| **[Хрущёвка 🎃 (Horror)](games/khrushchyovka.luau)** | `2873491823`<br>`82115753075808` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Entity ESP, Fullbright / NightVision, Infinite Stamina, Door Unlocks, Event Tracker |
| **[[⚔️] 1.8 KIT PVP](games/kit_pvp_1_8.luau)** | `2618305829`<br>`72393956865647` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Combat Assist, Reach Modifier, Velocity-smooth Safe Movement, Player ESP, Kit Auto-Select |
| **[[⚔️] Kit PVP FFA](games/kit_pvp_ffa.luau)** | `10774244015`<br>`75260404327641` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Minecraft 1.21 Voxel Combat Engine, Reach Modifier, Mace/Spear Fall-Smash Assist, Auto-Block, Knockback Controller, Player ESP |
| **[Lucky Block Race](games/lucky_block_race.luau)** | `10774987471`<br>`94106144703688` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | Intelligent Fast Block Miner (1..40), Auto Finish Gate, Arena & Mob Kill Aura, Auto Equip Best Gear, Proximity Drop Vacuum, Auto Parkour, Auto Rewards |
| **[[🌳] +1 Sword Vs Platforms](games/sword_vs_platforms.luau)** | `10768385990`<br>`96222041874857` | ![Stable](https://img.shields.io/badge/Stable-91DCB9?style=flat-square) | **Smart Gate Navigator** (100% Green/Gold Door Solver), Chest Harvester, Screen MultiPopup Auto-Clicker, AFK Zone Trainer, Auto Rebirth, Auto Best Weapon/Shield, Direct Teleports |
| **[Universal Engine](games/universal.luau)** | *Any Game* | ![Universal](https://img.shields.io/badge/Universal-F4A7C4?style=flat-square) | 3D Physics Flight, Noclip, Player ESP, Fullbright, Ctrl+Click TP, Anti-AFK (20 min bypass), Server Hop, Config Manager |

---

## 🌸 Visual Language & Architecture

All suites are unified under the **Sakura Rose × Material Design 3 (MD3)** design system:

* **Tonal Elevation (Hue 345)**: Stepped rose/plum surfaces (`#24191F` → `#2D1F26` → `#36262E` → `#422F39`) with `#F4A7C4` primary accents and `1px` tonal outlines instead of noisy boxes.
* **Authentic MD3 Controls**: Pill navigation rail, expanding-thumb switches (`48×28`) with Material `"check"` icons, expressive sliders with `primaryCont` value pills, `BuilderSans` + `RobotoMono` typography, and `MaterialIcons-Regular.ttf` ligature icons.
* **Compact Pill Minimize & Panic Key**: Minimize into a draggable corner pill or press **`[End]`** to detach all hooks, connections, and ScreenGuis cleanly.
* **Integrated Config / Save Manager**: Toggles, sliders, keybinds, and options persist automatically via `writefile` / `readfile` JSON profiles.
* **Cache-Busted HTTP Requests**: Every asset and script fetch includes a timestamped query parameter to bypass stale client caching.

---

## 📂 Repository Structure

```
potassium-hub/
├── loader.luau                # Smart Universe & PlaceId Auto-Detect Master Loader (Sakura MD3)
├── init.luau                  # Entrypoint alias for HttpGet
├── README.md                  # Complete documentation & game index
├── assets/
│   └── icon.png               # Suite branding
├── examples/
│   └── demo.luau              # Standalone Sakura MD3 demo
├── games/
│   ├── voxel_wars.luau        # Voxel Wars Suite (Sakura MD3)
│   ├── flick.luau             # [FPS] Flick Suite (Sakura MD3)
│   ├── steal_baddies.luau     # Jump To Steal Baddies! Suite
│   ├── lucky_islands.luau     # Lucky Islands Suite
│   ├── towers_of_fortune.luau # Towers of Fortune Suite
│   ├── texas_granny.luau      # Texas Granny Suite
│   ├── fling_arena.luau       # Fling Arena Suite
│   ├── khrushchyovka.luau     # Khrushchyovka [Horror] Suite
│   ├── kit_pvp_1_8.luau       # 1.8 KIT PVP Suite
│   ├── kit_pvp_ffa.luau       # Kit PVP FFA [1.21] Suite
│   ├── lucky_block_race.luau  # Lucky Block Race Suite
│   ├── sword_vs_platforms.luau# +1 Sword Vs Platforms Suite
│   └── universal.luau         # Universal Game Suite
└── src/
    └── ui/
        └── liquid_glass.luau  # Standalone Sakura Rose × MD3 UI Framework
```

---

## ⌨️ Keybindings

* **`RightShift`** / **`RightControl`** / **`V`** : Toggle GUI visibility
* **`End`** : **Universal Panic Button** (Instant detach and cleanup of all threads, hooks, and UIs)
* **`Space` / `LeftShift`** : Vertical climb / descent in 3D Flight
* **`Ctrl + LeftClick`** : Instant cursor teleport (Universal Suite)
* **Floating Sakura Pill** : Click the minimized pill to restore the menu anytime.

---

## 🔧 Standalone UI Framework & Demo

To explore or use the Sakura Rose MD3 UI framework independently in your own scripts:

```lua
-- Run the standalone Sakura MD3 demo:
loadstring(game:HttpGet("https://raw.githubusercontent.com/goggi22/potassium-hub/main/examples/demo.luau"))()
```

Or consume the library directly:

```lua
local SakuraMD3 = loadstring(game:HttpGet("https://raw.githubusercontent.com/goggi22/potassium-hub/main/src/ui/liquid_glass.luau"))()

local Hub = SakuraMD3.new({
    Title = "MY SCRIPT",
    Subtitle = "Powered by Sakura MD3",
    ConfigFolder = "MyScript",
    Keybind = Enum.KeyCode.RightControl,
    PanicKey = Enum.KeyCode.End,
})

local Tab = Hub:CreateTab("Combat", "⚔️")
Tab:AddToggle("Auto Attack", false, function(state)
    print("State:", state)
end, "AutoAttackFlag")

-- Save & Load Config
Hub:SaveConfig("default")
Hub:LoadConfig("default")
```

---

<div align="center">

Crafted for **[Potassium](https://github.com/goggi22/potassium-hub)** • Maintained by **goggi22**

</div>
