<p align="center">
  <img src="docs/media/banner.jpg" alt="Outhouse Airlift — 3D FPV Drone Delivery Simulator" width="100%" />
</p>

<h1 align="center">Outhouse Airlift</h1>

<p align="center">
  <strong>A deadpan-serious, photorealistic 3D FPV drone delivery simulator set on a Pacific Northwest homestead.</strong><br/>
  <code>Godot 4.8 Forward+</code> · <code>Blender 5.3.1 GLB</code> · <code>Poly Haven 2K CC0 PBR</code> · <code>v0.4 Playable Vertical Slice</code>
</p>

## Premise

When the homestead resident sprints down the dirt trail and locks the cedar outhouse door, an urgent intercom ping wakes your 5-inch carbon-fiber supply quadcopter on the cabin porch.

Swoop low over the porch supply table to auto-hook the requested item onto your physical magnetic winch, thread backyard hazards—fluttering clotheslines, Douglas fir branches, shifting crosswinds, corrugated metal shed RF static, and the mud puddle outside the door—and drop the payload cleanly. Thread the glowing **Crescent-Moon Vent** for a **2x Skill Shot**.

## Key Features

- **Studio Carbon-Fiber 6-DOF FPV Rig:** Matte carbon X-frame, titanium/copper brushless motors, LiPo + red strap, HD lens, VTX antenna, boost/charge-reactive LEDs, prop-wash dust, spring-damped Chase Cam (`V`), **Auto-Perch rapid recharge** on the porch H-pad, and a live gold **Ballistic Drop-Zone Predictor Ring**.
- **5 Physical Payloads with Distinct Flight Profiles:**

  | Payload | Mass | Hazard Sensitivity |
  | :--- | :---: | :--- |
  | **Toilet Paper (2-Ply)** | `0.25 kg` | High wind drag · Water-sensitive (rain & mud ruin) |
  | **Heavy Plunger** | `1.05 kg` | Heavy lift drain · High pendulum inertia |
  | **Phone + Power Bank** | `0.42 kg` | Fragile on hard impact · Water-sensitive |
  | **Bug Spray Can** | `0.50 kg` | Balanced utility run |
  | **Hot Coffee Mug** | `0.62 kg` | Fragile · Spills on aggressive banks (`> 28°`) |

- **Photogrammetry PNW Homestead:** Sculpted 136×136 undulating terrain with 3-layer 2K PBR splat shader + rain wetness, **13 CC0 Poly Haven photogrammetry models** (58+ pine & fir conifers, ferns, grass clumps, mossy boulders, shrubs, logs, stumps, rustic wooden supply cabinet, lanterns, barrels), a **wind-driven spinning Windmill Tower**, **6 knockable physics crates**, cabin chimney hearth smoke, and warm backlit outhouse crescent vent.
- **Dark-Glass FPV OSD, Compass & Title/Settings Overlay:** Translucent telemetry bar, live 360° **Compass Heading Strip** with target bearing chevron, left **AGL Altitude Tape**, right **Speed/Boost Gauge**, Artificial Horizon, 3D Waypoint Diamond, **4 aerial stunt combos** (`Under the Clothesline`, `Shed Roof Skim`, `Low-Altitude Razor`, `Windmill Slalom`), **Gold/Silver/Bronze** time-trial medals, and a launch Title Screen + `Esc` Pause/Settings menu (Sensitivity, FOV, Volume).
- **Procedural Spatial & Tactile Audio:** Real-time 4-rotor RPM synth, 3D positional outhouse door-knocking, plus synthesized PCM chimes (`sfx_synth.gd`) for cargo hook, stunt combos, delivery fanfares, and mud alerts.
- **Porch Upgrade Bench (Phase 4A):** Spend earned delivery points on persistent hardware upgrades (**6S LiPo**, **Waterproof Cargo Pod**, **Gyro-Stabilized Winch**, **Crossfire High-Gain Antenna**) saved locally to `user://save_stats.cfg`.

## Quickstart

1. Install **Godot 4.4+ (Standard)** from [godotengine.org/download/macos](https://godotengine.org/download/macos/).
2. Clone this repository and open **Godot → Import → `project.godot`**.
3. Press **F5** to launch the playable homestead immediately.

## Controls

| Action | Keyboard / Mouse | Gamepad (Mode 2) |
| :--- | :--- | :--- |
| **Pitch / Roll** | `W A S D` or `Arrow Keys` | Right Stick |
| **Climb / Descend** | `Space` / `C`, `Ctrl`, `Z`, `Right-Click`, `Scroll`, or Look-to-Dive (`W`) | Left Stick Up / Down |
| **Yaw / Gimbal Look** | `Mouse` (click to capture) or `Q` / `E` | Left Stick Left / Right |
| **Turbo Boost** | `Shift` | `R2` / Right Trigger |
| **Grab / Release Winch** | Auto-Hook on low flyby · `F` or `Left Click` to drop | `A` / `Cross` |
| **Toggle Acro / Stabilized** | `M` | `Select` / `Back` |
| **Cycle Camera (FPV / Drop / Chase)** | `V` | `Y` / `Triangle` |
| **Porch Upgrade Bench** | `U` (with `1`–`4` to purchase) | — |
| **Cycle Weather (Golden / Storm / Night)** | `T` | — |
| **Spotlight / NVG / Reset / Pause** | `L` / `N` / `R` / `Esc` | — |

## Project Structure

```text
Outhouse.Airlift/
├── project.godot                   # Godot 4.4+ Forward+ configuration & InputMap
├── assets/
│   ├── models/                     # 7 Blender 5.3.1 hero .glb assets (Z-up -> Y-up)
│   └── textures/                   # 5 Poly Haven 2K PBR sets + 2 HDRI skies
├── scenes/
│   ├── homestead_main.tscn         # Primary backyard level & lighting rig
│   ├── drone.tscn                  # 6-DOF quadcopter, cameras, spotlight & audio
│   └── fpv_hud.tscn                # Dark-glass FPV OSD layout
├── scripts/
│   ├── drone_controller.gd         # Stabilized/Acro physics, pendulum winch, upgrades
│   ├── mission_director.gd         # Requests, panic loop, scoring, weather, persistence
│   ├── upgrade_manager.gd          # Porch upgrade bench & persistent stats/unlocks
│   ├── homestead_world_builder.gd  # 6,500 grass instances, forest, porch, rain, bursts
│   ├── pbr_lookdev_loader.gd       # Runtime PBR map & hero GLB loader
│   ├── fpv_hud.gd                  # Dark-glass theme, Artificial Horizon, 3D waypoint
│   ├── payload_item.gd             # Mass, spill, rain-soak, mud-ruin & impact logic
│   ├── outhouse_zone.gd            # Standard drop & Crescent-Moon 2x skill-shot zone
│   ├── drone_audio.gd              # Procedural 4-rotor RPM audio synth
│   └── outhouse_audio.gd           # 3D spatial door-knocking audio synth
├── shaders/
│   ├── fpv_optics.gdshader         # Lens barrel distortion, CA, vignette, RF static, NVG
│   └── grass_wind.gdshader         # GPU wind-sway vertex shader for MultiMesh grass
└── docs/
    ├── ART_AND_TECH_BIBLE.md       # Visual direction & technical standards
    ├── ASSET_MANIFEST.md           # Hero model & texture specifications
    └── media/banner.jpg            # Studio key art banner
```

## Production Roadmap

- [x] **Phase 1 — Core Vertical Slice:** Godot 4 Forward+ scaffold, 6-DOF PID/Acro flight, swinging winch physics, FPV lens shader, Art & Tech Bible.
- [x] **Phase 2 — Hero Assets & PBR Look-Dev:** 7 custom Blender 5.3.1 `.glb` models, 5 Poly Haven 2K CC0 PBR material sets, Golden Hour & Storm HDRI skies.
- [x] **Phase 3 — Spatial Audio & Visual Overhaul:** Procedural 4-motor synth, 3D outhouse knocking, 6,500 wind-swaying grass blades, PNW forest, PBR outhouse override, dark-glass OSD with Artificial Horizon & 3D Waypoint.
- [x] **Phase 4A — Upgrades, Juice & Persistence:** Porch Upgrade Bench (`6S LiPo`, `Waterproof Pod`, `Gyro Winch`, `Crossfire Antenna`), delivery particle bursts, rain-soak wiring, and persistent high-score/unlock save file.
- [ ] **Phase 4B — Release Packaging:** Resident dash-in animation, macOS `.app` & Windows `.exe` export presets, itch.io / Steam store capsule art.

## Asset Credits

- **PBR Materials & HDRIs:** Poly Haven (CC0 1.0 Public Domain) — `forest_ground`, `dirt_trail`, `wet_mud`, `wood_planks`, `corrugated_metal`, Golden Hour & Storm HDRIs.
- **3D Hero Meshes:** Modeled & exported in Blender 5.3.1 (`outhouse_hero.glb`, `fpv_quadcopter.glb`, and 5 supply payload models).
