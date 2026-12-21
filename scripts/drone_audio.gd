extends AudioStreamPlayer
class_name DroneAudioSynth

## 4-motor brushless hum + prop wash (Godot 4).
## Both layers are looping samples rendered once at start-up; each frame only moves pitch and volume
## from DroneController telemetry. (Pushing samples from GDScript every frame starved the web build,
## and browsers cannot play an AudioStreamGenerator as a sample.)

const SAMPLE_RATE := 22050
const LOOP_SECONDS := 2
const LOOP_BASE_HZ := 132.0
## Whole numbers of cycles per loop, so the loop has no click: ~132 Hz detuned x1.000/1.015/0.989/1.027.
const MOTOR_CYCLES: Array[int] = [264, 268, 261, 271]

@export var master_gain: float = 0.16

var _drone: DroneController
var _wash: AudioStreamPlayer
var _hz_s: float = 132.0
var _amp_s: float = 0.4
var _wash_s: float = 0.03

func _ready() -> void:
	_drone = get_parent() as DroneController
	stream = make_loop(motor_samples())
	_wash = AudioStreamPlayer.new()
	_wash.name = "PropWash"
	_wash.stream = make_loop(noise_samples())
	add_child(_wash)
	_apply_levels()
	play()
	_wash.play()

static func motor_samples() -> PackedFloat32Array:
	var n := SAMPLE_RATE * LOOP_SECONDS
	var out := PackedFloat32Array()
	out.resize(n)
	for cycles: int in MOTOR_CYCLES:
		var step := float(cycles) / n
		for i in n:
			var ph := fmod(i * step, 1.0)
			# Saw + soft sine harmonic blend for realistic brushless prop hum
			out[i] += ((ph * 2.0 - 1.0) * 0.45 + sin(ph * TAU * 2.0) * 0.55) * 0.25
	return out

static func noise_samples() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(SAMPLE_RATE * LOOP_SECONDS)
	for i in out.size():
		out[i] = randf() * 2.0 - 1.0
	return out

static func make_loop(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := make_wav(samples)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples.size()
	return wav

static func make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	return wav

func _process(delta: float) -> void:
	if _drone == null:
		return
	var spd := _drone.linear_velocity.length()
	var load_kg := _drone.carried_item.item_mass_kg if _drone.carried_item != null else 0.0
	var base_hz := 132.0 + _drone.throttle_norm * 165.0 + spd * 8.5 + load_kg * 28.0
	var amp_t := master_gain * (0.42 + _drone.throttle_norm * 0.58)
	var wash_t := clampf(0.03 + spd * 0.008, 0.02, 0.14)
	# Smooth toward telemetry so throttle blips spool up/down like real motors (no zipper noise)
	var k := 1.0 - exp(-delta * 9.0)
	_hz_s = lerpf(_hz_s, base_hz, k)
	_amp_s = lerpf(_amp_s, amp_t, k)
	_wash_s = lerpf(_wash_s, wash_t, k)
	_apply_levels()

func _apply_levels() -> void:
	pitch_scale = maxf(_hz_s / LOOP_BASE_HZ, 0.05)
	volume_db = linear_to_db(_amp_s)
	_wash.volume_db = linear_to_db(_wash_s)
