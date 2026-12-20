extends AudioStreamPlayer3D
class_name OuthouseSpatialAudio

## Spatial 3D Outhouse Door Knock & Muffled Urgency Synth
## Mounted inside the outhouse: naturally attenuates with distance and gets frantic as panic climbs.

@export var sample_rate: float = 22050.0

var _playback: AudioStreamGeneratorPlayback
var _outhouse: OuthouseZone
var _knock_timer: float = 2.0
var _knock_env: float = 0.0
var _phase: float = 0.0

func _ready() -> void:
	_outhouse = get_parent() as OuthouseZone
	max_distance = 32.0
	unit_size = 5.0
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = sample_rate
	gen.buffer_length = 0.1
	stream = gen
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func _process(delta: float) -> void:
	if _playback == null or _outhouse == null:
		return

	if _outhouse.panic_level > 45.0:
		_knock_timer -= delta
		if _knock_timer <= 0.0:
			_knock_env = 1.0
			var urgency := clampf((_outhouse.panic_level - 45.0) / 55.0, 0.0, 1.0)
			_knock_timer = lerpf(2.2, 0.42, urgency)

	var frames := _playback.get_frames_available()
	for _i in frames:
		var out := 0.0
		if _knock_env > 0.002:
			_phase += 118.0 / sample_rate
			var thud := sin(_phase * TAU) * 0.75 + (randf() * 2.0 - 1.0) * 0.25
			out = thud * _knock_env * 0.65
			_knock_env *= 0.9965
		_playback.push_frame(Vector2(out, out))
