extends Node
class_name AudioManager

## Captain's Log v0.9.0 — Procedural AudioManager (zero external audio assets)
## Every sound is synthesized into an AudioStreamWAV once at startup (web-safe: no threads,
## no AudioStreamGenerator needed for one-shots). Godot's web runtime resumes the browser
## AudioContext on the first user gesture, so nothing plays (or throws) before that.
##
## Voices: door-kick thud, text-excuse chime, gnome bowling clatter, magnetic TP snap,
## Throne Room flush + delivery fanfare, and the 3D Big Dave grill sizzle loop.
## The drone rotor hum lives in DroneAudioSynth (throttle-reactive generator).
## Also owns the HUD mute toggle (button + [M] key), persisted to user://audio.cfg.

const RATE: int = 22050
const SAVE_PATH: String = "user://audio.cfg"

var muted: bool = false
var _streams: Dictionary = {}
var _voices: Dictionary = {}
var _sizzle: AudioStreamPlayer3D
var _mute_btn: Button
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("audio_manager")
	_rng.seed = 90210
	_load_pref()
	_build_streams()
	for key: String in _streams.keys():
		if key == "sizzle":
			continue
		var p := AudioStreamPlayer.new()
		p.stream = _streams[key]
		p.volume_db = _base_db(key)
		add_child(p)
		_voices[key] = p
	_build_mute_button()
	_apply_mute()

func _base_db(key: String) -> float:
	match key:
		"thud": return -2.0
		"chime": return -7.0
		"clatter": return -5.0
		"snap": return -5.0
		"flush": return -6.0
		"fanfare": return -6.0
	return -6.0

# ---------------------------------------------------------------- public API

func play_door_thud() -> void: _play("thud")
func play_text_chime() -> void: _play("chime")
func play_gnome_clatter() -> void: _play("clatter")
func play_tp_snap() -> void: _play("snap")

## Throne Room victory: flush swell, then the fanfare lands as the water drains.
func play_flush_fanfare() -> void:
	_play("flush")
	if is_inside_tree():
		get_tree().create_timer(1.05).timeout.connect(func() -> void: _play("fanfare"))

## Attach the looping 3D Big Dave grill sizzle at a world position.
func start_grill_sizzle(world_pos: Vector3, parent: Node) -> void:
	if _sizzle != null or parent == null or not _streams.has("sizzle"):
		return
	_sizzle = AudioStreamPlayer3D.new()
	_sizzle.stream = _streams["sizzle"]
	_sizzle.unit_size = 3.0
	_sizzle.max_distance = 22.0
	_sizzle.volume_db = -3.0
	_sizzle.autoplay = false
	parent.add_child(_sizzle)
	_sizzle.global_position = world_pos
	_sizzle.play()

func toggle_mute() -> void:
	muted = not muted
	_apply_mute()
	_save_pref()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()

# ---------------------------------------------------------------- internals

func _play(key: String) -> void:
	var p: AudioStreamPlayer = _voices.get(key) as AudioStreamPlayer
	if p != null and not muted:
		p.play()

func _apply_mute() -> void:
	AudioServer.set_bus_mute(0, muted)
	if _mute_btn != null:
		_mute_btn.text = "SND OFF" if muted else "SND ON"
		_mute_btn.modulate = Color(1.0, 0.55, 0.5) if muted else Color(1, 1, 1)

func _load_pref() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		muted = bool(cf.get_value("audio", "muted", false))

func _save_pref() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "muted", muted)
	cf.save(SAVE_PATH)

func _build_mute_button() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_mute_btn = Button.new()
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.anchor_left = 1.0
	_mute_btn.anchor_right = 1.0
	_mute_btn.offset_left = -96.0
	_mute_btn.offset_right = -14.0
	_mute_btn.offset_top = 54.0
	_mute_btn.offset_bottom = 88.0
	_mute_btn.add_theme_font_size_override("font_size", 12)
	_mute_btn.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.13, 0.72)
	sb.border_color = Color(0.75, 0.85, 0.95, 0.40)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	_mute_btn.add_theme_stylebox_override("normal", sb)
	_mute_btn.add_theme_stylebox_override("hover", sb)
	_mute_btn.add_theme_stylebox_override("pressed", sb)
	_mute_btn.pressed.connect(toggle_mute)
	layer.add_child(_mute_btn)

# ---------------------------------------------------------------- synthesis

func _build_streams() -> void:
	_streams["thud"] = _synth_thud()
	_streams["chime"] = _synth_chime()
	_streams["clatter"] = _synth_clatter()
	_streams["snap"] = _synth_snap()
	_streams["flush"] = _synth_flush()
	_streams["fanfare"] = _synth_fanfare()
	_streams["sizzle"] = _synth_sizzle()

func _to_wav(buf: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	# Peak-normalize anything that would clip (hard clipping crackles on phone speakers)
	var peak: float = 0.0
	for v: float in buf:
		peak = maxf(peak, absf(v))
	var gain: float = 0.88 / peak if peak > 0.88 else 1.0
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	var idx: int = 0
	for s: float in buf:
		var pcm: int = clampi(int(s * gain * 32767.0), -32768, 32767)
		data[idx] = pcm & 0xFF
		data[idx + 1] = (pcm >> 8) & 0xFF
		idx += 2
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = buf.size()
	return wav

func _noise() -> float:
	return _rng.randf() * 2.0 - 1.0

## Door-kick: boom sweep (120→42 Hz) + wooden crack transient + rattle tail.
func _synth_thud() -> AudioStreamWAV:
	var n: int = int(0.42 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(RATE)
		var f: float = 42.0 + 80.0 * exp(-t * 16.0)
		phase += f / float(RATE)
		var body: float = sin(TAU * phase) * exp(-t * 7.5)
		var crack: float = _noise() * exp(-t * 90.0) * 0.8
		var rattle: float = sin(TAU * 310.0 * t) * exp(-t * 28.0) * 0.18
		buf[i] = body * 0.95 + crack + rattle
	return _to_wav(buf)

## Phone notification: two bright bell tones (E6 → A6), inharmonic partial for a glassy ring.
func _synth_chime() -> AudioStreamWAV:
	var n: int = int(0.62 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var notes: Array[Array] = [[1318.5, 0.0], [1760.0, 0.15]]
	for nt: Array in notes:
		var f: float = nt[0]
		var start: int = int(float(nt[1]) * RATE)
		for i: int in range(start, n):
			var t: float = float(i - start) / float(RATE)
			var env: float = exp(-t * 7.0) * minf(1.0, t * 400.0)
			var v: float = sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.76 * t) * 0.18 * exp(-t * 14.0)
			buf[i] += v * env * 0.45
	return _to_wav(buf)

## Ceramic gnome bowling: a rolling rumble, then pin-style clatter hits that bunch up.
func _synth_clatter() -> AudioStreamWAV:
	var n: int = int(1.0 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var hits: Array[float] = [0.0, 0.07, 0.15, 0.22, 0.28, 0.35, 0.40, 0.47, 0.52, 0.60]
	var pings: Array[float] = [1850.0, 2340.0, 1420.0, 2790.0, 1630.0, 2120.0, 3050.0, 1290.0, 2480.0, 1760.0]
	for h: int in hits.size():
		var start: int = int(hits[h] * RATE)
		var amp: float = 0.9 - float(h) * 0.06
		for i: int in range(start, mini(n, start + int(0.30 * RATE))):
			var t: float = float(i - start) / float(RATE)
			var tick: float = _noise() * exp(-t * 160.0) * 0.55
			var ring: float = sin(TAU * pings[h] * t) * exp(-t * 22.0) * 0.4
			var thunk: float = sin(TAU * (190.0 + float(h) * 11.0) * t) * exp(-t * 35.0) * 0.5
			buf[i] += (tick + ring + thunk) * amp
	for i: int in n:
		var t2: float = float(i) / float(RATE)
		buf[i] += _noise() * 0.07 * exp(-t2 * 3.0)
		buf[i] = clampf(buf[i] * 0.8, -1.0, 1.0)
	return _to_wav(buf)

## Magnetic TP grab: tiny click, rising magnetic whine, solid latch clunk.
func _synth_snap() -> AudioStreamWAV:
	var n: int = int(0.20 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(RATE)
		var click: float = _noise() * exp(-t * 400.0) * 0.5
		var whine_env: float = sin(clampf(t / 0.07, 0.0, 1.0) * PI) if t < 0.07 else 0.0
		phase += (500.0 + 1700.0 * clampf(t / 0.07, 0.0, 1.0)) / float(RATE)
		var whine: float = sin(TAU * phase) * whine_env * 0.35
		var clunk_t: float = maxf(0.0, t - 0.07)
		var clunk: float = (sin(TAU * 165.0 * clunk_t) * 0.8 + _noise() * 0.2) * exp(-clunk_t * 38.0) * (1.0 if t >= 0.07 else 0.0)
		buf[i] = clampf(click + whine + clunk * 0.85, -1.0, 1.0)
	return _to_wav(buf)

## Toilet flush: whoosh swell (low-passed noise), then a gurgling drain.
func _synth_flush() -> AudioStreamWAV:
	var n: int = int(1.9 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(RATE)
		var swell: float = clampf(t / 0.45, 0.0, 1.0)
		var tail: float = exp(-maxf(0.0, t - 0.55) * 1.7)
		var env: float = swell * tail
		var cutoff: float = lerpf(0.55, 0.12, clampf(t / 1.9, 0.0, 1.0))
		lp += (_noise() - lp) * cutoff
		var gurgle: float = 0.0
		if t > 0.9:
			var wob: float = sin(TAU * 7.0 * t) * 0.5 + 0.5
			gurgle = sin(TAU * (240.0 + 160.0 * wob) * t) * wob * 0.22 * exp(-(t - 0.9) * 1.6)
		buf[i] = lp * env * 1.5 + gurgle
	return _to_wav(buf)

## Delivery fanfare: brassy C-major arpeggio into a held chord.
func _synth_fanfare() -> AudioStreamWAV:
	var n: int = int(1.5 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var seq: Array[Array] = [
		[523.25, 0.00, 0.16], [659.25, 0.14, 0.16], [783.99, 0.28, 0.16], [1046.5, 0.42, 1.0]
	]
	for nt: Array in seq:
		var f: float = nt[0]
		var start: int = int(float(nt[1]) * RATE)
		var length: float = nt[2]
		for i: int in range(start, mini(n, start + int(length * RATE))):
			var t: float = float(i - start) / float(RATE)
			var att: float = minf(1.0, t * 60.0)
			var rel: float = exp(-maxf(0.0, t - (length - 0.12)) * 18.0) if length < 0.5 else exp(-t * 2.2)
			var v: float = 0.0
			for h: int in 4:
				v += sin(TAU * f * float(h + 1) * t) / float(h + 1)
			buf[i] += v * att * rel * 0.30
		if f == 1046.5:
			for fx: float in [659.25, 783.99]:
				for i: int in range(start, n):
					var t2: float = float(i - start) / float(RATE)
					buf[i] += (sin(TAU * fx * t2) + sin(TAU * fx * 2.0 * t2) * 0.35) * minf(1.0, t2 * 60.0) * exp(-t2 * 2.2) * 0.12
	for i: int in n:
		buf[i] = clampf(buf[i], -1.0, 1.0)
	return _to_wav(buf)

## Seamless sizzle loop: hissing high-passed noise + random fat-crackle pops.
func _synth_sizzle() -> AudioStreamWAV:
	var n: int = int(1.6 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var prev: float = 0.0
	for i: int in n:
		var x: float = _noise()
		var hp: float = x - prev
		prev = x
		buf[i] = hp * 0.22
	for _p: int in 46:
		var start: int = _rng.randi_range(0, n - 1)
		var amp: float = _rng.randf_range(0.25, 0.8)
		var decay: float = _rng.randf_range(300.0, 900.0)
		for k: int in int(0.012 * RATE):
			var idx: int = (start + k) % n
			buf[idx] += _noise() * amp * exp(-float(k) / float(RATE) * decay)
	return _to_wav(buf, true)
