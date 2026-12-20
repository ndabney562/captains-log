# Outhouse Airlift — Art & Technical Design Bible

## 1. Visual Direction & Camera Identity
- **Setting:** Late-autumn Pacific Northwest rural homestead—weathered cedar planks, damp gravel ruts, dense Douglas fir & pine treeline, rusted corrugated galvanized tin roofs, warm tungsten porch/outhouse lantern light against cool amber dusk mist.
- **Tone:** Deadpan realism meets absurd domestic urgency. Zero cartoon colors, zero neon arcade rings in final art (diegetic world markers only—glowing porch lantern, outhouse interior light spilling through the crescent-moon cutout, subtle FPV AR reticle on the goggles HUD).
- **Camera Optics (`shaders/fpv_optics.gdshader`):**
  - 110°–120° diagonal wide-angle action cam (GoPro/DJI O3 feel) with subtle barrel distortion (`k1 = 0.08`), mild edge chromatic aberration, fine ISO sensor grain, and dynamic RF interference/scanline breakup when flying behind the corrugated metal garden shed or at range.
  - Camera uptilt (`12°` default in Stabilized, `20°` in Acro) + subtle high-frequency rotor vibration scaled by throttle + dynamic FOV kick under Turbo Boost.

## 2. Lighting & Rendering Pipeline (Godot 4 Forward+)
- **Tone Mapping:** `ACES Filmic` (`tonemap_mode = 3`) with physical exposure (`1.05` Golden Hour, `0.92` Storm, `0.85` Night).
- **Global Illumination:** `SDFGI` enabled on desktop/Apple Silicon for realistic warm bounce light from the porch lantern and dirt trail.
- **Atmosphere:** `VolumetricFog` (low density golden haze at dusk, thicker cool mist during rainstorm, dramatic nose-spotlight beam cone during Night Run).
- **Shadows & AO:** Soft PCF directional shadows (`2048–4096`) + `SSAO` for grounded contact shadows under the supply table, porch steps, outhouse base, and grass clusters.

## 3. 6-DOF Quadcopter Flight Physics (`scripts/drone_controller.gd`)
- **RigidBody3D Architecture:** True physics-driven quadcopter (`mass = 1.15 kg` dry, `linear_damp = 0.55`, `angular_damp = 4.5`), NOT kinematic teleportation.
- **Stabilized Mode (Cine / GPS):**
  - PID attitude controller maps stick/WASD inputs to target pitch/roll angles (`±24°`, `±32°` under boost) and computes real corrective torque + thrust vectoring so the drone leans physically into every maneuver and self-levels smoothly on release.
  - Altitude hold PID maintains crisp hover when throttle is neutral, with **ground effect** cushion below `1.0m`.
- **Acro Rate Mode (Manual FPV):**
  - Unlocked angular rate controller (`deg/s` pitch/roll/yaw rates with expo curve) and manual throttle thrust along the drone's local `+Y` axis.
- **Physical Payload Winch:**
  - Hooked payloads attach via a real damped spring-pendulum constraint (`0.65m` tether) that pulls back on the drone's center of mass and swings dynamically through turns and wind gusts.
  - Heavy cargo (Plunger `1.1 kg`) noticeably shifts thrust demand and inertia; light cargo (Toilet Paper `0.25 kg`) catches crosswinds; Coffee Mug (`0.62 kg`) tracks tilt angle and spills if banked past `28°`.

## 4. Audio Architecture (Phase 3 Target)
- **Propulsion:** Multi-layer looping brushless motor hum + prop-wash broadband noise pitched dynamically by total motor RPM and payload load.
- **Spatial Outhouse Audio (`AudioStreamPlayer3D` inside the outhouse):** Low-pass filtered (`600 Hz`) muffled voice lines & wooden door knocks that get clearer as you fly right up to the crescent-moon vent.
- **Ambient Bed:** Wind through pines, distant crows/crickets, rain patter on corrugated tin roof.
