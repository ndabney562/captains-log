# Handoff

- **Goal:** Ship Captain's Log (Outhouse Airlift) — deadpan-serious FPV drone delivery & In-Law Backyard BBQ arcade sim in Godot 4.4+ with clean WebGL2 + desktop performance and procedural audio.
- **Done:** (newest first; move older entries to docs/HANDOFF-ARCHIVE.md once this file passes about 20 KB)
  - 2026-12-20: Live Playwright + Metal WebGL2/FPS/audio QA audit on `https://ndabney562.github.io/captains-log/` (v0.9.0, `7df1593`, headless Chromium 1280×800 with `ANGLE Metal Renderer: Apple M1 Pro`):
    - **WebGL2:** Supported, `isContextLost: false`, `crossOriginIsolated: false`, canvas `1280×800`, HTTP 200, 0 failed network requests; 3D porch/homestead scene + HUD rendered cleanly.
    - **FPS / Frame-time regression:** `9.3 FPS` avg (`47` frames in `5033.2 ms`), `p50: 100.1 ms`, `p95: 133.3 ms`, `p99: 133.3 ms`, `max: 133.3 ms`, `47/47` frames >33.3 ms and >50 ms.
    - **Audio & Console Errors:** `AudioContext` `running` (`48000 Hz`), but Godot logged 2 audio stream errors (`WARNING: /root/HomesteadMain/Outhouse/OuthouseSpatialAudio is trying to play a sample from a stream that cannot be sampled.` and `WARNING: /root/HomesteadMain/Drone/DroneAudio is trying to play a sample from a stream that cannot be sampled.` at `scene/audio/audio_stream_player_internal.cpp:176`) plus 1 `pageerror` (`The root document of this element is not valid for pointer lock.`).
- **In progress:** Phase 4 (Porch Upgrade Bench, persistent saves, delivery celebration bursts, export presets).
- **Next step (exact):** Fix the washed-out yellow/white daylight on the web build (`_upgrade_cinematic_lighting` in `scripts/homestead_world_builder.gd`; it was there before the speed fix). Then find the ~1.2 s hitch in the first seconds of flight: it is in the old and new builds; first-use shader compilation is suspected, not proven. Budgets are guarded by `tests/test_web_performance.gd`; measure with `tools/perf_probe.gd`.
- **Blockers:** None.
- **Last test result:** 2026-12-21: all four `tests/test_*.gd` pass and 23 GLBs valid. A pointer-lock `pageerror` still shows in automated Playwright runs of both builds; not checked in a normal browser by hand.
- **Last commit hash:** 7df1593 (`gemini/initial-scaffold`)
- **Model + timestamp:** Antigravity (Gemini 4 Neon Medium), 2026-12-20T19:56:00-0500

<!-- hivemind:auto -->
- **Last commit hash:** 5fcdb81
- **Model + timestamp:** claude / 2026-12-21T17:12:05-0500
<!-- /hivemind:auto -->
