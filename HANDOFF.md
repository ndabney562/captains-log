# Handoff

- **Goal:** Ship Captain's Log (Outhouse Airlift) — deadpan-serious FPV drone delivery & In-Law Backyard BBQ arcade sim in Godot 4.4+ with clean WebGL2 + desktop performance and procedural audio.
- **Done:** (newest first; move older entries to docs/HANDOFF-ARCHIVE.md once this file passes about 20 KB)
  - 2026-12-21: Fixed the burned-out yellow/white yard. Cause, tested one setting at a time from one camera: fog painted over the sky (63% of the picture burned out, 19% with fog off), plus a brightness/contrast/saturation boost after tone mapping and a ground tint above 1.0. Clear, rain and night now live only in `scripts/weather_look.gd`. Same camera now: 6% (bulbs and white paint). Check with `tools/perf_probe.gd -- --cam=3.2,2.6,-8.5,3.2,1.6,-16 --max-clipped=12`; add `--weather=1` or `2` for rain or night.
  - 2026-12-20: Live Playwright + Metal WebGL2/FPS/audio QA audit on `https://ndabney562.github.io/captains-log/` (v0.9.0, `7df1593`, headless Chromium 1280×800 with `ANGLE Metal Renderer: Apple M1 Pro`):
    - **WebGL2:** Supported, `isContextLost: false`, `crossOriginIsolated: false`, canvas `1280×800`, HTTP 200, 0 failed network requests; 3D porch/homestead scene + HUD rendered cleanly.
    - **FPS / Frame-time regression:** `9.3 FPS` avg (`47` frames in `5033.2 ms`), `p50: 100.1 ms`, `p95: 133.3 ms`, `p99: 133.3 ms`, `max: 133.3 ms`, `47/47` frames >33.3 ms and >50 ms.
    - **Audio & Console Errors:** `AudioContext` `running` (`48000 Hz`), but Godot logged 2 audio stream errors (`WARNING: /root/HomesteadMain/Outhouse/OuthouseSpatialAudio is trying to play a sample from a stream that cannot be sampled.` and `WARNING: /root/HomesteadMain/Drone/DroneAudio is trying to play a sample from a stream that cannot be sampled.` at `scene/audio/audio_stream_player_internal.cpp:176`) plus 1 `pageerror` (`The root document of this element is not valid for pointer lock.`).
- **In progress:** Phase 4 (Porch Upgrade Bench, persistent saves, delivery celebration bursts, export presets).
- **Next step (exact):** Get PR #1 (thinned models and the daylight fix) reviewed and merged, then re-measure the live site. Then give Big Dave a real walk: `bbq_big_dave.glb` has no skeleton, so he slides across the yard. A ~1.2 s hitch early in flight shows in some runs of old and new builds, not all; cause unproven. Budgets are guarded by `tests/test_web_performance.gd`; measure with `tools/perf_probe.gd`.
- **Blockers:** None.
- **Last test result:** 2026-12-21, Playwright 1280x800 on a heavily loaded Mac: live flight 7.9 fps before, 23.6 fps after PR #2; a local build with PR #1 as well ran at 64.9 fps. The two "stream that cannot be sampled" audio warnings from 2026-12-20 are gone from the live console. All five `tests/test_*.gd` pass. The pointer-lock `pageerror` appears only when the automated window is not in front; with it focused, the lock works after a click.

<!-- hivemind:auto -->
- **Last commit hash:** 5fcdb81
- **Model + timestamp:** claude / 2026-12-21T17:12:05-0500
<!-- /hivemind:auto -->
