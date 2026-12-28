<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/ndabney562/ndabney562/main/assets/banners/captains-log-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/ndabney562/ndabney562/main/assets/banners/captains-log-light.svg">
  <img alt="Captain's Log" src="https://raw.githubusercontent.com/ndabney562/ndabney562/main/assets/banners/captains-log-dark.svg" width="100%">
</picture>

<br/>

<p>
  <a href="https://ndabney562.github.io/captains-log/"><b>Play Live ↗</b></a> ·
  <code>Godot 4.8 · Metal · WebGL2 · iOS</code> ·
  <a href="#features">Features</a> ·
  <a href="#controls">Controls</a> ·
  <a href="#build--export">Build</a> ·
  <a href="#connected-projects">Connected Projects</a> ·
  <a href="https://github.com/ndabney562">← Noah Dabney</a>
</p>

</div>

> [!TIP]
> **Play in any browser (desktop or iPhone):** Open [ndabney562.github.io/captains-log](https://ndabney562.github.io/captains-log/) — zero install, WebGL2 graphics, auto-detected dual-thumb touch controls on mobile, and Bluetooth controller support.

**Captain's Log** is a 3D photorealistic FPV drone delivery simulator built in **Godot 4.8**. Pilot a quadcopter across a Pacific Northwest homestead, swoop over the porch supply table to auto-hook urgent payloads on a physics tether, thread the crescent-moon outhouse vent for 2× skill shots, and outrun rising panic across the five-chapter **Story** mode and the **90-second Captain's Rush** blitz mode.

- **Web (Desktop & Mobile Safari):** Live single-threaded WebGL2 build on GitHub Pages with auto-detected iPhone/Android dual-thumb FPV touch HUD.
- **macOS (Apple Silicon & Intel):** Native Universal `.app` bundle with Forward+ / Metal PBR lighting and custom studio `.icns` icon.
- **iOS (iPhone & iPad):** Native landscape Xcode project with CoreHaptics, touch HUD, and full Bluetooth gamepad support (Backbone, Xbox, DualSense).

<a href="docs/media/gameplay.mp4"><img src="docs/media/gameplay.gif" width="100%" alt="Gameplay clip"></a>

<p align="center"><i>Real gameplay. Tap the clip for the full video.</i></p>

<table>
<tr>
<td width="33%"><img src="docs/media/shot-1.jpg" width="100%" alt="Inside the outhouse with no paper, ready to launch the drone"></td>
<td width="33%"><img src="docs/media/shot-2.jpg" width="100%" alt="Flying the roll past the laundry line"></td>
<td width="33%"><img src="docs/media/shot-3.jpg" width="100%" alt="Dropping the roll onto the outhouse"></td>
</tr>
</table>

## Features

| System | Details |
|---|---|
| **Flight Physics & Modes** | 6-DOF quadcopter flight with Stabilized & Acro modes, turbo boost, live wind gusts, live 5-segment homestead windsock, and battery perch-charging on the porch pad |
| **Ballistic Payload & Stunts** | Auto-hook magnetic winch with pendulum cargo physics, a thin ring where the drop will land, Crescent-Moon Vent 2× bullseyes, and **Hawk Escort (+250)** aerial stunt |
| **Story & Rush** | Five chapters of one very long afternoon, each with its own errands, grade and drone upgrade, plus a 90-second rush (`+8s` a delivery, `+14s` through the moon) |
| **Screens & Audio** | The yard fills the picture: one line of story, one goal and thin bars. Every sound is made in code, and door knocks come from where the door is |
| **Dynamic PNW Atmosphere** | Golden Hour (drifting sun motes), Storm Gale, and Night Run (fireflies, drone spotlight, and NVG toggle) |

## Controls

| Action | Desktop (Keyboard / Mouse) | Gamepad (Backbone / Xbox / DualSense) | Touch (iPhone / iPad) |
|---|---|---|---|
| **Up, down, turn** | `Space` up · `C`/`Ctrl` down · Mouse/`Q`/`E` turn | Left stick · `L2` down | Up/down pill · drag to turn |
| **Fly** | `W` `A` `S` `D` | Right stick | Left stick |
| **Boost** | `Shift` | `R2` | Boost |
| **Drop** | `F` or left click | `A` / Cross | Drop |
| **Camera / light / night view** | `V` · `L` · `N` | `Y` (camera) · `R1` (light; night view is keyboard `N` or Pause menu) | Pause menu |
| **In the outhouse** | hold `Space`/`E` push · `F`/`Enter` launch · `K` hold the door · `1`/`2` (or `T`/`Y`) answer a text | Keyboard or touch buttons (no gamepad bindings yet) | On-screen buttons |
| **Home / pause** | `R` · `Esc` | `B` · `Start` | Pause menu · II |

## Build & Export

Requires **Godot 4.8** with export templates installed. Active development and automatic GitHub Pages deploys currently run from the default branch (`gemini/initial-scaffold`), as well as `main`.

```bash
# WebGL2 (HTML5 — auto-deployed via GitHub Actions on push)
./tools/build_web.sh

# macOS Universal .app (writes dist/Outhouse Airlift.app)
./tools/build_macos.sh

# iOS Xcode project, arm64 (writes dist/ios/OuthouseAirlift.xcodeproj)
./tools/build_ios.sh
```

> Note: `./tools/build_macos.sh` and `./tools/build_ios.sh` currently output `dist/Outhouse Airlift.app` and `dist/ios/OuthouseAirlift.xcodeproj` from the project's original working title.

## Connected Projects

- **[World Simulator](https://github.com/ndabney562/world-simulator)** — Continuous-scale 3D simulation from a `63 µm` human cell to Brooklyn PBR streets, Earth, and the solar system ([Live ↗](https://ndabney562.github.io/world-simulator/))
- **[EUGENEICKS](https://github.com/ndabney562/eugeneicks)** — Comedic urgent-care 3D wave-survival FPS for iPhone, iPad, and web ([Play 3D ↗](https://ndabney562.github.io/eugeneicks/))
- **[Plane Boarding Sim](https://github.com/ndabney562/plane-boarding-sim)** — Interactive 144-passenger airplane boarding simulator ([Live ↗](https://ndabney562.github.io/plane-boarding-sim/))
- **[Noah Dabney Portfolio](https://ndabney562.github.io/)** — Interactive Engineering Portfolio & Architecture Case Studies
