# Changelog

All notable changes to **Outhouse Airlift** are documented here.

## [0.4.0] - 2026-12-20
### Added
- **Porch Upgrade Bench (`scripts/upgrade_manager.gd`):** Spend earned points (`U` menu, keys `1`–`4`) on persistent upgrades: **6S LiPo Pack**, **Waterproof Cargo Pod**, **Gyro-Stabilized Winch**, and **Crossfire High-Gain Antenna**.
- **Persistent Progression:** Best score, best streak, total deliveries, and unlocked upgrades saved automatically to `user://save_stats.cfg`.
- **Delivery Celebration Burst:** 3D golden particle burst at the outhouse on successful delivery (amplified for Crescent-Moon 2x Skill Shots).
- **Repository Polish:** Studio key art banner (`docs/media/banner.jpg`), full `README.md`, and `CHANGELOG.md`.

### Fixed
- Wired live rainstorm state (`weather_idx == 1`) into `DroneController` so water-sensitive payloads accurately take rain damage unless protected by the Waterproof Cargo Pod.

## [0.3.0] - 2026-12-20
### Changed
- **Visual & Look-Dev Overhaul (`scripts/homestead_world_builder.gd`, `shaders/grass_wind.gdshader`):** Added 6,500 GPU wind-swaying grass blades, 48 PNW conifers, 36 boulders, cabin porch deck & tin roof, glowing windows, charging pad, fluttering clothesline with collider, split-rail fence, storm rain particles, live winch tether, and 2K Poly Haven PBR material overrides on `outhouse_hero.glb`.
- **Jitter-Free 6-DOF Flight (`scripts/drone_controller.gd`):** Locked angular axes in Stabilized mode and drove smooth banking on `GimbalPivot` and `VisualRig`; added carbon-fiber FPV prop guards.
- **Dark-Glass FPV OSD (`scripts/fpv_hud.gd`):** Styled translucent glass panels, live Artificial Horizon, and 3D-projected Waypoint Diamond.

## [0.2.0] - 2026-12-20
### Added
- 7 Blender 5.3.1 hero `.glb` models (`outhouse_hero`, `fpv_quadcopter`, 5 supply items).
- 5 Poly Haven 2K CC0 PBR texture sets + Golden Hour & Storm HDRI skies.
- Procedural 4-rotor drone audio (`scripts/drone_audio.gd`) and 3D spatial outhouse knocking audio (`scripts/outhouse_audio.gd`).

## [0.1.0] - 2026-12-19
### Added
- Initial Godot 4 Forward+ vertical slice scaffold, core scripts, shaders, and documentation.
