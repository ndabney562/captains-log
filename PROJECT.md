# Outhouse Airlift — Studio Project Overview

**Engine:** Godot 4.3 / 4.4+ (Forward+ Renderer, ACES Filmic, Volumetric Fog, SSAO, 3D RigidBody PID Physics)  
**Asset Pipeline:** LocalTripo3D + Blender 5.3.1 (`.glb`) + Poly Haven / AmbientCG 4K CC0 PBR Materials & HDRIs  
**Location:** `~/AI.Stuff/Apps/Outhouse.Airlift`

## Concept
A deadpan-serious, photorealistic first-person drone (FPV) delivery simulator set on a Pacific Northwest rural homestead. When the resident dashes down the dirt trail and locks the outhouse door, an emergency intercom ping activates your 5" supply quadcopter on the cabin porch. Hook the requested item with your physical magnetic winch, thread backyard hazards (clotheslines, pine branches, crosswinds, metal shed signal static, mud puddles), and deliver it cleanly—or nail the **Crescent-Moon Vent** for a 2x Skill Shot.

## How to Run (Vertical Slice)
1. Download **Godot 4.4+ (Standard, macOS Universal)** from https://godotengine.org/download/macos/ (~100 MB, drag into `/Applications`).
2. Open Godot → **Import** → select `~/AI.Stuff/Apps/Outhouse.Airlift/project.godot`.
3. Press **F5** (Play) to fly the playable Forward+ vertical slice immediately.

## Controls (Keyboard + Mouse + Gamepad Mode 2)
| Action | Keyboard / Mouse | Gamepad (Mode 2) |
|---|---|---|
| Pitch / Roll (Fly) | `W A S D` / `Up Down` | Right Stick |
| Climb / Descend | `Space` / `C` | Left Stick Up/Down |
| Yaw / Look | `Mouse` (click to capture) or `Q` / `E` / `Left Right` | Left Stick Left/Right |
| Turbo Boost | `Shift` | Right Trigger (`R2`) |
| Winch Grab / Drop | `Auto-Hook` on flyby; `F` or `Left Click` to drop | `A / Cross` |
| Stabilized / Acro FPV | `M` | `Select / Back` |
| Camera (FPV / Drop / Chase) | `V` | `Y / Triangle` |
| Weather / Time Cycle | `T` (Golden Hour → Rainstorm → Night Run) | — |
| Spotlight / NVG / Reset | `L` / `N` / `R` | — |

## Production Milestones
- **Phase 1 (Complete):** Studio Godot 4 project scaffold, Art & Tech Bible, Hero Asset Manifest, 6-DOF RigidBody PID quadcopter controller, physical swinging winch payload system, FPV lens post-processing shader, Forward+ Homestead vertical slice.
- **Phase 2 (Next):** Generate & retopo hero `.glb` models in **LocalTripo3D + Blender 5.3.1** (see `docs/ASSET_MANIFEST.md`) and drop 4K CC0 PBR textures + HDRI sky into `assets/textures/`.
- **Phase 3:** Layered spatial audio (real 4-motor RPM audio + muffled directional voice lines from inside the outhouse) + rain/mud wetness shaders + resident animation.
- **Phase 4:** Upgrades (waterproof cargo pod, extended 6S LiPo, precision winch), Steam/itch.io macOS & Windows export.
