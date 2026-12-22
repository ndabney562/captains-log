# Handoff

- **Goal:** Ship Captain's Log (Outhouse Airlift) — deadpan-serious FPV drone delivery & In-Law Backyard BBQ arcade sim in Godot 4.4+ with clean WebGL2 + desktop performance and procedural audio.
- **Done:** (newest first; move older entries to docs/HANDOFF-ARCHIVE.md once this file passes about 20 KB)
  - 2026-12-21: Big Dave is now a realistic, rigged man (`tools/build_big_dave_walker.py`, `scripts/big_dave.gd`): a recorded walk driven by distance, so planted feet stay put, and a stop at the grill. Rebuilding needs the Rocketbox files in `~/AI.Stuff/Apps/Game.Art.Kit/source/rbx`. `tests/test_big_dave.gd` guards foot slip, arm swing, his textures and a clear path. Godot 4.8 cannot read the colour JPEGs Blender 5.3 writes, so his textures stay PNG.
  - 2026-12-21: PR #1 merged and published. Live flight measured at 103 fps (Playwright 1280x800, Metal, loaded Mac), 23.6 fps before it. One 725 ms hitch in that run.
  - 2026-12-21: Fixed the burned-out yellow/white yard. Cause, tested one setting at a time from one camera: fog painted over the sky (63% of the picture burned out, 19% with fog off), plus a brightness/contrast/saturation boost after tone mapping and a ground tint above 1.0. Clear, rain and night now live only in `scripts/weather_look.gd`. Same camera now: 6% (bulbs and white paint). Check with `tools/perf_probe.gd -- --cam=3.2,2.6,-8.5,3.2,1.6,-16 --max-clipped=12`; add `--weather=1` or `2` for rain or night.
  - 2026-12-20: Live Playwright + Metal WebGL2/FPS/audio QA audit on `https://ndabney562.github.io/captains-log/` (v0.9.0, `7df1593`, headless Chromium 1280×800 with `ANGLE Metal Renderer: Apple M1 Pro`):
    - **WebGL2:** Supported, `isContextLost: false`, `crossOriginIsolated: false`, canvas `1280×800`, HTTP 200, 0 failed network requests; 3D porch/homestead scene + HUD rendered cleanly.
    - **FPS / Frame-time regression:** `9.3 FPS` avg (`47` frames in `5033.2 ms`), `p50: 100.1 ms`, `p95: 133.3 ms`, `p99: 133.3 ms`, `max: 133.3 ms`, `47/47` frames >33.3 ms and >50 ms.
    - **Audio & Console Errors:** `AudioContext` `running` (`48000 Hz`), but Godot logged 2 audio stream errors (`WARNING: /root/HomesteadMain/Outhouse/OuthouseSpatialAudio is trying to play a sample from a stream that cannot be sampled.` and `WARNING: /root/HomesteadMain/Drone/DroneAudio is trying to play a sample from a stream that cannot be sampled.` at `scene/audio/audio_stream_player_internal.cpp:176`) plus 1 `pageerror` (`The root document of this element is not valid for pointer lock.`).
- **In progress:** Phase 4 (Porch Upgrade Bench, persistent saves, delivery celebration bursts, export presets).
- **Next step (exact):** Give Barnaby the dog a real skeleton and trot: `bbq_dog_barnaby.glb` is still a toy figure that slides. Then find the single long hitch early in flight (0.7 to 1.2 s, shows in some runs of old and new builds; cause unproven). Budgets are guarded by `tests/test_web_performance.gd`; measure with `tools/perf_probe.gd`. Pointer lock throws one `pageerror` when the window is not in front.
- **Blockers:** None.
- **Last test result:** 2026-12-21, Playwright 1280x800 on a heavily loaded Mac: live flight 7.9 fps before, 23.6 fps after PR #2; a local build with PR #1 as well ran at 64.9 fps. The two "stream that cannot be sampled" audio warnings from 2026-12-20 are gone from the live console. All six `tests/test_*.gd` pass. The pointer-lock `pageerror` appears only when the automated window is not in front; with it focused, the lock works after a click.

<!-- hivemind:auto -->
- **Last commit hash:** 5fcdb81
- **Model + timestamp:** claude / 2026-12-21T17:12:05-0500
<!-- /hivemind:auto -->
