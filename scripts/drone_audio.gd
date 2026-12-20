extends AudioStreamPlayer
class_name DroneAudioSynth

## Real-time 4-Motor Brushless Quadcopter + Prop-Wash Audio Synthesizer (Godot 4)
## Drives harmonic motor whine + broadband air wash directly from DroneController telemetry.

@export var sample_rate: float = 22050.0
@export var master_gain: float = 0.16

var _playback: AudioStreamGeneratorPlayback
var _phases: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _detunes: PackedFloat32Array = PackedFloat32Array([1.0, 1.014, 0.988, 1.026])
var _drone: DroneController

func _ready() -> void:
	_drone = get_parent() as DroneController
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = sample_rate
	gen.buffer_length = 0.08
	stream = gen
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	if _playback == null or _drone == null:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var spd := _drone.linear_velocity.length()
	var load_kg := _drone.carried_item.item_mass_kg if _drone.carried_item != null else 0.0
	var base_hz := 132.0 + _drone.throttle_norm * 165.0 + spd * 8.5 + load_kg * 28.0
	var amp := master_gain * (0.42 + _drone.throttle_norm * 0.58)
	var wash_amp := clampf(0.03 + spd * 0.008, 0.02, 0.14)

	for _i in frames:
		var sig := 0.0
		for m in 4:
			var inc := (base_hz * _detunes[m]) / sample_rate
			_phases[m] = fmod(_phases[m] + inc, 1.0)
			# Saw + soft sine harmonic blend for realistic brushless prop hum
			var ph := _phases[m]
			var saw := ph * 2.0 - 1.0
			var sine := sin(ph * TAU * 2.0)
			sig += (saw * 0.45 + sine * 0.55) * 0.25
		var wash := (randf() * 2.0 - 1.0) * wash_amp
		var out := clampf(sig * amp + wash, -0.85, 0.85)
		_playback.push_frame(Vector2(out, out))
