# Changelog

All notable changes to **Outhouse Airlift** are documented here.

## [Unreleased]
### Added
- **A story in five chapters:** The brisket, Uncle Rick's sushi, Rain and coffee, The chili contest, Someone's knocking. Each has its own errands, pace and ending. You can get caught and try again, and a finished chapter gets a grade and an upgrade to pick. The 90-second rush is still there.
- Big Dave can see the drone. Fly low or behind him, or suspicion climbs.
- A can of store-bought chili to swap in at the picnic table.

### Changed
- **New look on every screen:** the yard fills the picture, with one line of story, one goal and thin bars over it. The title, story pages, flying, outhouse, pause, upgrades and settings all match, on desktop and on a phone held either way.
- **The inside of the outhouse** is built from the yard's boards, with daylight between them and through the moon, a plank door that rattles, a lantern and an empty roll. It was flat orange walls.
- The outhouse door glows in the shape of the moon instead of a yellow square.
- The upgrades have plain names. Sound moved into Settings; `M` no longer mutes, because it also switched the flight mode.

### Fixed
- The loading page shows the game's name instead of the engine's logo.
- Launch always starts on the pad. Holding push while launching used to fling the parked drone away.
- The conifers are full-size firs with real needles. They used to be 1 m sapling scans stretched 3 to 8 times, so the needles looked like paper strips.
- The grass is green in the evening sun instead of yellow.
- Wooded hills rise all round the yard. The ground used to stop at a flat dark band.
- Flights no longer freeze the first time an effect or lamp appears: the yard is prepared behind a short "Getting the yard ready" screen.
- The grass no longer breaks up into black specks, near or far.
- The drone no longer has tall needles sticking out of it.
- Grill smoke, chimney smoke and rotor dust are soft puffs instead of see-through balls.

### Changed
- **Big Dave is a realistic man who walks:** he strolls around the barbecue with a recorded walk and stops to look after the grill. He used to be a toy figure that slid through the yard and the laundry.
- Two conifer groups near the barbecue moved outward, and shrubs no longer grow on his path. Shrubs placed after a skipped one land in new spots.

## [0.9.0] - 2026-12-20
### Added
- **Procedural `AudioManager` (`scripts/audio_manager.gd`):** zero external assets; every sound is synthesized once into `AudioStreamWAV` (web-safe, plays after the first user gesture). Door-kick bass thud, Mom/Brother-in-Law text chime, gnome bowling clatter, 3.0 m magnetic TP snap, Throne Room flush + delivery fanfare, and a looping 3D Big Dave grill sizzle.
- **HUD mute toggle:** `SND ON/OFF` button (top-right) and `M` key, persisted in `user://audio.cfg`.
- Door kicks now give a decaying camera shake in the Throne Room.
### Changed
- Rotor hum now spools smoothly with throttle (no zipper noise).
- **BBQ tuning:** door-knock window 5.0s → 3.6s, text window 6.0s → 5.0s, longer opening grace (9s/14s), knock/text can no longer chain back-to-back (3s gap), softer penalties (knock +20% suspicion, redline −12 dignity), gentler Sushi/Chili strain (33/s, 40/s), surge spikes capped at 94%, faster cool-down (50/s).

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
