# Handoff

- **Goal:** Ship Captain's Log (Outhouse Airlift) — deadpan-serious FPV drone delivery & In-Law Backyard BBQ arcade sim in Godot 4.4+ with clean WebGL2 + desktop performance and procedural audio.
- **Done:** (newest first; move older entries to docs/HANDOFF-ARCHIVE.md once this file passes about 20 KB)
  - 2026-12-20: Live Playwright + Metal WebGL2/FPS/audio QA audit on `https://ndabney562.github.io/captains-log/` (v0.9.0, `7df1593`, headless Chromium 1280×800 with `ANGLE Metal Renderer: Apple M1 Pro`):
    - **WebGL2:** Supported, `isContextLost: false`, `crossOriginIsolated: false`, canvas `1280×800`, HTTP 200, 0 failed network requests; 3D porch/homestead scene + HUD rendered cleanly.
    - **FPS / Frame-time regression:** `9.3 FPS` avg (`47` frames in `5033.2 ms`), `p50: 100.1 ms`, `p95: 133.3 ms`, `p99: 133.3 ms`, `max: 133.3 ms`, `47/47` frames >33.3 ms and >50 ms.
    - **Audio & Console Errors:** `AudioContext` `running` (`48000 Hz`), but Godot logged 2 audio stream errors (`WARNING: /root/HomesteadMain/Outhouse/OuthouseSpatialAudio is trying to play a sample from a stream that cannot be sampled.` and `WARNING: /root/HomesteadMain/Drone/DroneAudio is trying to play a sample from a stream that cannot be sampled.` at `scene/audio/audio_stream_player_internal.cpp:176`) plus 1 `pageerror` (`The root document of this element is not valid for pointer lock.`).
- **In progress:** Phase 4 (Porch Upgrade Bench, persistent saves, delivery celebration bursts, export presets) + WebGL2 frame-time & audio-sample warning triage.
- **Next step (exact):** [Assigned: Antigravity | Claude Code | Gemini App] Investigate the `~100 ms` WebGL2 frame time (`9.3 FPS` on M1 Pro Metal, likely Forward+/SDFGI/SSAO or `AudioStreamGenerator` sample playback in Web export), fix `OuthouseSpatialAudio` / `DroneAudio` "stream that cannot be sampled" warnings, and guard `Input.mouse_mode = Input.MOUSE_MODE_CAPTURED` against invalid pointer-lock contexts.
- **Blockers:** None.
- **Last test result:** Live Playwright Metal WebGL2 audit 2026-12-20 on `https://ndabney562.github.io/captains-log/`: 0 HTTP/network errors, `AudioContext` running, `9.3 FPS` (`100.1 ms` median, `133.3 ms` max), 2 Godot audio console errors, 1 pointer-lock `pageerror`.
- **Last commit hash:** 7df1593 (`gemini/initial-scaffold`)
- **Model + timestamp:** Antigravity (Gemini 4 Neon Medium), 2026-12-20T19:56:00-0500
