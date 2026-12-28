# Outhouse Airlift — First-3s Flight Warmup Inventory

**Date:** 2026-12-27  
**Queue ID:** `GQ-2026-12-26-47`  
**Repo / Base Commit:** `Apps/Outhouse.Airlift` (`origin/gemini/initial-scaffold` @ `8369fbc`)  
**Follow-up to:** `GQ-2026-12-26-01` (`docs/research/2026-12-26-outhouse-airlift-web-flight-hitch-audit-1fekQXvB.md`)  
**Scope:** Read-only local inspection (zero code edits) of `HANDOFF.md`, `tests/test_web_performance.gd`, and flight-start scripts to list every `MeshInstance3D`, `GPUParticles3D`/`CPUParticles3D`, material variant, and `AudioStreamPlayer` entering view in the first 3 s of flight, mapped to the ranked WebGL2/Compatibility warmup plan.

---

## 1. Context from `HANDOFF.md` & `tests/test_web_performance.gd`

- **`HANDOFF.md:10`:** Notes a ~1.2 s hitch in the first seconds of flight present in both old and new web builds; first-use shader compilation is suspected. Budgets are guarded by `tests/test_web_performance.gd` and measured with `tools/perf_probe.gd`.
- **`tests/test_web_performance.gd:1–46`:** Already enforces:
  - Per-prop triangle budgets across 11 `assets/models/env/*_1k.gltf` models (`L22–28`).
  - `MeshMerger.instantiate("res://assets/models/homestead_chimney.glb")` merging to 1 child / `<= 8` surfaces with shared mesh reuse (`L30–37`).
  - Pre-rendered `AudioStreamWAV` samples in `drone_audio.gd` and `outhouse_audio.gd` with no `AudioStreamGenerator.new` per-frame synthesis (`L39–43`).
- **Gap:** `tests/test_web_performance.gd` does **not** yet verify 1-frame shader/particle warmup before `launch_drone_from_throne()` (`scripts/mission_director.gd:254`).

---

## 2. First-3s Flight Node, Particle, Material & Audio Inventory

Triggered when the player leaves the enclosed Throne Room via `launch_drone_from_throne()` (`scripts/mission_director.gd:254`, called from `scripts/fpv_hud.gd:208` / `scripts/mission_director.gd:324`):

### A. `GPUParticles3D` (Highest WebGL2 First-Use Shader Compile Risk)

*(No `CPUParticles3D` nodes are used in `scripts/`.)*

| Node / Variable | Location | Initial State | First-3s Trigger & Material Variant |
|---|---|---|---|
| `PropWashDust` (`_prop_wash`) | `scripts/drone_controller.gd:291–315` | `emitting = false` (`L295`) | Flipped `emitting = (agl < 2.6)` immediately on takeoff (`L519`); `ParticleProcessMaterial` ring (`L296–306`) + `TRANSPARENCY_ALPHA` draw pass (`L311–314`). |
| `GoldenHourMotes` (`_sun_motes`) | `scripts/homestead_world_builder.gd:1152–1176` | `emitting = true` (`L1156`) | Enters camera frustum on leaving Throne Room (`weather_idx == 0`, `L1209`); `TRANSPARENCY_ALPHA` draw pass (`L1170`). |
| Chimney `smoke` | `scripts/homestead_world_builder.gd:402–419` | Active in world | Enters frustum when cabin/porch is visible; `TRANSPARENCY_ALPHA` draw pass (`L419`). |
| `bbq_smoke` | `scripts/homestead_world_builder.gd:968–978` | Active in world | Enters frustum over BBQ zone; `TRANSPARENCY_ALPHA` draw pass (`L978`). |
| `StormRain` (`_rain_particles`) | `scripts/homestead_world_builder.gd:875–897` | `emitting = false` (`L879`) | Flipped on during rain weather (`L1205`), `amount = 1400`, `TRANSPARENCY_ALPHA` (`L893`). |
| `NightFireflies` (`_fireflies`) | `scripts/homestead_world_builder.gd:1126–1149` | `emitting = false` (`L1130`) | Flipped on at night (`weather_idx == 2`, `L1207`). |
| Celebration `burst` | `scripts/homestead_world_builder.gd:1246–1272` | Spawned dynamically | Spawned on delivery celebration (`L1272`); outside first 3 s unless pre-warmed. |

### B. `MeshInstance3D` & Material Variants Entering View on Takeoff

| Node / Group | Location | Material / Shader Variant | First-3s Visibility Transition |
|---|---|---|---|
| `BallisticDropPredictor` (`_drop_ring`) + `_arc_beads` | `scripts/drone_controller.gd:318–346` | `_drop_ring_mat` (`StandardMaterial3D`: `SHADING_MODE_UNSHADED`, `TRANSPARENCY_ALPHA`, `emission_enabled = true`, `L326–333`) | Created `visible = false` (`L321`); flipped `visible = true` during flight (`L683, L703`). |
| `_tp_ribbon` segments | `scripts/drone_controller.gd:348–361` | Ribbon `StandardMaterial3D` | Hidden until active flight/payload (`L630–654`). |
| `ObjectiveBeacon` (`_beacon`) | `scripts/mission_director.gd:188–205` | `_beacon_mat` (`StandardMaterial3D`: `SHADING_MODE_UNSHADED`, `TRANSPARENCY_ALPHA`, `emission_enabled = true`, `CULL_DISABLED`, `L196–204`) | Hidden while `in_throne`; flipped `visible = not in_throne` on launch (`L528`). |
| Drone frame/props (`plate`, `st`, `batt`, `strap`, `cam_box`, `lens`, `ant_stem`, propellers) | `scripts/drone_controller.gd:150–236` | Opaque PBR `carbon`, `titanium`, `copper`, `lipo_mat`, `strap_mat`, `lmat`, plus alpha `prop_mat` (`TRANSPARENCY_ALPHA`, `L235`) | Enters FPV/chase view immediately on camera switch to drone. |
| Sculpted Homestead Terrain (`terrain_inst`) | `scripts/homestead_world_builder.gd:198–214` | Custom `ShaderMaterial` (`res://shaders/homestead_terrain.gdshader`, 3-layer 2K PBR splat + `rain_wetness`, `L198–200, L1235`) | First full-screen draw when camera exits the enclosed Throne Room. |
| Outhouse & Porch/Cabin/Shed meshes (`deck`, `step`, `post`, GLB overrides) | `scripts/homestead_world_builder.gd:72–73, 244–272, 324–360` | Shared PBR `wood_mat`, `tin_mat`, `iron_mat`, `dark_trim` (`StandardMaterial3D` via `_make_pbr_mat`, `L229–230`) | First exterior frustum draw after Throne Room. |

### C. `AudioStreamPlayer` / `AudioStreamPlayer3D` Active in First 3 s

| Node / Script | Location | Stream Type & Notes |
|---|---|---|
| `DroneAudio` + `_wash` (`AudioStreamPlayer`) | `scripts/drone_audio.gd:1, 18, 26, 31–32` | Pre-rendered `AudioStreamWAV` loops (guarded by `tests/test_web_performance.gd:39–43`). |
| `OuthouseSpatialAudio` (`AudioStreamPlayer3D`) | `scripts/outhouse_audio.gd:1, 36` | Pre-rendered knock `AudioStreamWAV` (guarded by `tests/test_web_performance.gd:41–43`). |
| `AudioManager` pooled `AudioStreamPlayer`s + `_sizzle` (`AudioStreamPlayer3D`) | `scripts/audio_manager.gd:20, 33, 53–76` | UI/event voices (`thud`, `chime`, `clatter`, `snap`, `flush`, `fanfare`) + spatial BBQ `_sizzle`. |
| `SfxSynth` (`AudioStreamPlayer`) | `scripts/sfx_synth.gd:7–10, 69, 99` | One-shot synthesized SFX player. |

---

## 3. Mapping to Ranked Warmup Plan (`GQ-2026-12-26-01`)

| Priority | Audit Rank (`GQ-2026-12-26-01`) | Exact Nodes / Materials to Include in 1-Frame Hidden Warmup Pass |
|---:|---|---|
| **P1** | Rank #1: Synchronous Compatibility (WebGL2) GLSL shader/pipeline compile on first draw | 1. Temporarily set `emitting = true` for 1–2 frames during loading/title on `PropWashDust` (`drone_controller.gd:295`), `StormRain` (`homestead_world_builder.gd:879`), and `NightFireflies` (`L1130`), plus ensure `GoldenHourMotes`, chimney `smoke`, and `bbq_smoke` are inside a 1-frame camera warmup frustum.<br>2. Temporarily render 1 frame with `BallisticDropPredictor` (`_drop_ring`, `drone_controller.gd:321`), `_arc_beads`, `_tp_ribbon`, and `ObjectiveBeacon` (`mission_director.gd:528`) set `visible = true` in front of the camera (tiny scale or behind title overlay) so their unshaded+alpha+emission and `CULL_DISABLED` shader permutations compile before launch.<br>3. Render 1 frame looking at `terrain_inst` (`homestead_terrain.gdshader`) and one sample of each exterior PBR material (`wood_mat`, `tin_mat`, `iron_mat`, `prop_mat`) before dismissing the title/throne screen. |
| **P2** | Rank #2: WebGL2 texture upload / mipmap generation on first draw | Pre-draw `terrain_inst` (`2K` 3-layer splat textures bound at `homestead_world_builder.gd:225–227`) and exterior PBR materials (`wood_planks`, `corrugated_metal`, `L72–73`) in the same 1-frame warmup pass so WebGL texture uploads complete before flight. |
| **P3** | Rank #3: AudioContext / stream startup stall | `drone_audio.gd` and `outhouse_audio.gd` already pre-render `AudioStreamWAV` (no per-frame generator); verify Web Audio unlock happens on the first user click (Launch button) and check `HANDOFF.md:8` warning (`cannot be sampled` at `audio_stream_player_internal.cpp:176`) if still reproducing on current Web export. |
| **P4** | Verification | Measure before/after first-3s max frame time with `tools/perf_probe.gd` and Chrome DevTools Performance trace (looking for `glCompileProgram` / `glLinkProgram` spikes right after `launch_drone_from_throne()`). |
