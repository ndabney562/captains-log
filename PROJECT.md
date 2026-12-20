# Outhouse Airlift — Studio Project Overview

**Engine:** Godot 4.4+ (Forward+ Renderer, ACES Filmic, Volumetric Fog, SSAO, SDFGI, 3D RigidBody Physics)  
**Asset Pipeline:** Blender 5.3.1 (`.glb`) + Poly Haven 2K CC0 PBR Materials & HDRIs  
**Repository:** `ndabney562/outhouse-airlift` (local: `~/AI.Stuff/Apps/Outhouse.Airlift`)

## Concept
A deadpan-serious, photorealistic first-person drone (FPV) delivery simulator set on a Pacific Northwest rural homestead. When the resident dashes down the dirt trail and locks the outhouse door, an emergency intercom ping activates your 5" supply quadcopter on the cabin porch. Hook the requested item with your physical magnetic winch, thread backyard hazards (clotheslines, pine branches, crosswinds, metal shed signal static, mud puddles), and deliver it cleanly—or nail the **Crescent-Moon Vent** for a 2x Skill Shot.

## How to Run
1. Install **Godot 4.4+ (Standard, macOS Universal)** from https://godotengine.org/download/macos/.
2. Open Godot → **Import** → select `~/AI.Stuff/Apps/Outhouse.Airlift/project.godot`.
3. Press **F5** (Play) to fly immediately.

## Production Milestones
- **Phase 1 (Complete):** Godot 4 Forward+ scaffold, Art & Tech Bible, Asset Manifest, 6-DOF quadcopter controller, physical swinging winch payload system, FPV lens post-processing shader.
- **Phase 2 (Complete):** 7 custom Blender 5.3.1 hero `.glb` models, 5 Poly Haven 2K CC0 PBR material sets (`forest_ground`, `dirt_trail`, `wet_mud`, `wood_planks`, `corrugated_metal`), Golden Hour & Storm HDRI skies, runtime `PBRLookdevLoader`.
- **Phase 3 (Complete):** Procedural 4-rotor RPM audio synth, 3D spatial outhouse knocking synth, full environment dressing (`HomesteadWorldBuilder`: 6,500 GPU wind-swaying grass blades, 48 PNW conifers, boulders, porch deck, clothesline, fence, rain particles, winch tether, beacons), jitter-free stabilized flight, and dark-glass FPV OSD with Artificial Horizon & 3D Waypoint Diamond.
- **Phase 4 (In Progress):** Porch Upgrade Bench (`6S LiPo`, `Waterproof Cargo Pod`, `Gyro-Stabilized Winch`, `Crossfire Antenna`), persistent high-score/upgrade saves, delivery celebration particle bursts, and macOS/Windows export presets.
