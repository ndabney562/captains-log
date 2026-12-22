# Look C and Five Chapters Implementation Plan

> **For agentic workers:** executed natively, in one session, task by task, with a fresh review of the whole branch at the end.

**Goal:** Ship the approved look on every screen and a five-chapter story you can lose.

**Architecture:** Chapter text and numbers live in one data file. MissionDirector runs the phase (title, log page, outhouse, flying, over) and emits state; FPVHud only draws it and sends choices back as signals. The parked drone is locked by a single flag.

**Tech Stack:** Godot 4.8 GDScript, web export.

**Spec:** docs/superpowers/specs/2026-12-22-look-c-chapters-design.md

## Global Constraints
- Test run: `Godot --headless --path . --script res://tests/<file>.gd`; all files pass before each push.
- Anything first drawn in flight joins `ShaderWarmup.GROUP`.
- Sentence case everywhere except League Gothic titles. No points or percentages in the story.
- Never commit Godot's stray `*.import` / `*.uid` edits to files this change does not touch.

## Review Focus
1. Space held from the outhouse into launch: the drone starts on the pad.
2. Goal item ruined, soaked or lost off the map: it returns to the table and the chapter can still be finished.
3. Caught while flying with cargo, then Try again: clean cargo, bars, weather and phase.
4. An old save with no chapter data: opens at chapter 1 and keeps settings and upgrades.
5. Pause or Menu in the middle of a knock or text: timers stop, and leaving to the title clears them.

### Task 1: Parked drone
Files: `scripts/drone_controller.gd`, `scripts/mission_director.gd`, `tests/test_launch.gd`.
Produces: `DroneController.set_parked(on: bool)`, `var parked: bool`.
- [ ] Test: in the main scene, hold `throttle_up` in the outhouse for 3 s, launch, wait 10 physics steps: height is within 1 m of the pad's 2.2.
- [ ] Fails; implement (parked freezes the body and skips the physics step; reset also writes the physics server transform); passes; commit.

### Task 2: Chapters, rules and saving
Files: `scripts/story_chapters.gd`, `scripts/throne_room_controller.gd`, `scripts/upgrade_manager.gd`, `scripts/big_dave.gd`, `tests/test_story.gd`.
Produces: `StoryChapters.LIST: Array[Dictionary]`, `StoryChapters.caught_line(reason, chapter)`, `ThroneRoomController.start_chapter(ch)`, signal `caught(reason: String)` (`"seen"` or `"dignity"`), `lose_dignity(amount)`, `UpgradeManager.chapters_done: int`, `finish_chapter(i, grade)`, `grant(index) -> bool`, `last_excuse_line: String`, `BigDave.can_see(point: Vector3) -> bool`.
- [ ] Tests: five chapters, every errand names a real item, milestones match errands; suspicion 100 and dignity 0 each emit `caught` once; old save loads; `can_see` true ahead and high, false behind, low or far.
- [ ] Fails; implement; passes; commit.

### Task 3: Screens
Files: `scripts/ui_look.gd`, `scripts/fpv_hud.gd`, `scenes/fpv_hud.tscn`, `scripts/mobile_touch_hud.gd`, `assets/fonts/`, `tests/test_screens.gd`.
Produces: signals `chapter_chosen(i)`, `rush_chosen`, `log_closed`, `retry_chosen`, `next_chosen`, `upgrade_chosen(i)`, `menu_chosen`, `launch_pressed`; methods `show_title(done)`, `show_log_page(ch, extra)`, `show_chapter_end(info)`, `show_caught(info)`, `show_upgrades(owned)`, `update_telemetry(state)`.
- [ ] Tests: each page has one gold button and buttons at least 44 phone px high; nothing overlaps or leaves the screen at 852x393, 1920x1080 and 390x844; the goal names the item.
- [ ] Fails; implement; passes; commit.

### Task 4: Chapter flow
Files: `scripts/mission_director.gd`, `scripts/payload_item.gd`, `scenes/homestead_main.tscn`, `tests/test_chapter_flow.gd`.
- [ ] Tests: each chapter can be played start to finish by script; caught then retry is clean; the chili timer catches you; battery loss costs dignity.
- [ ] Fails; implement; passes; commit.

### Task 5: Outhouse inside
Files: `scripts/outhouse_interior.gd`, `scripts/throne_room_controller.gd`. Make visuals look better.
- [ ] Test: walls use the yard's plank material and the door still rattles; compare pictures before and after; commit.

### Task 6: Play, document, ship
- [ ] All tests, web export, play on desktop and phone sizes, CHANGELOG and HANDOFF, review, merge, check live.
